import crypto from 'node:crypto';
import { AppError } from './auth.service';
import { NotificationService } from './notification.service';
import {
  DocumentVerificationStatus,
  FacilityApplicationAdminFilter,
  FacilityApplicationCreateInput,
  FacilityApplicationDocumentRecord,
  FacilityApplicationPatch,
  FacilityApplicationRecord,
  FacilityApplicationRepository,
  FacilityApplicationStatus,
  FacilityDocumentType,
} from '../repositories/facilityApplication.repository';
import { AuthRepository } from '../repositories/auth.repository';
import {
  hashPassword,
  hashSha256,
  signAccessToken,
  signRefreshToken,
  UserRole,
} from '../utils/crypto';
import { normalizeEthiopianPhone } from '../utils/phone';
import {
  readFacilityDocument,
  validateFacilityDocumentBuffer,
  writeFacilityDocument,
} from '../utils/facilityDocuments';

export const REQUIRED_DOCUMENT_TYPES: FacilityDocumentType[] = [
  'OPERATING_LICENSE',
  'REGISTRATION_CERTIFICATE',
];

const INVITATION_TTL_MS = 7 * 24 * 60 * 60_000;
const REFRESH_EXPIRY_DAYS = 14;

type ActorRole = 'APPLICANT' | 'SYSTEM_ADMIN' | 'FACILITY_ADMIN';

function isUniqueViolation(err: unknown): boolean {
  return (
    typeof err === 'object' &&
    err !== null &&
    (err as { code?: string }).code === '23505'
  );
}

function applicationReference(): string {
  const year = new Date().getUTCFullYear();
  const suffix = crypto.randomBytes(3).toString('hex').toUpperCase();
  return `MC-FAC-${year}-${suffix}`;
}

export class FacilityApplicationService {
  constructor(
    private readonly repo: FacilityApplicationRepository,
    private readonly notifications: NotificationService,
    private readonly authRepo: AuthRepository
  ) {}

  private async notify(
    userId: string | null | undefined,
    titleEn: string,
    titleAm: string,
    bodyEn: string,
    bodyAm: string
  ) {
    if (!userId) return;
    try {
      await this.notifications.dispatch({
        recipientUserId: userId,
        titleEn,
        titleAm,
        bodyEn,
        bodyAm,
      });
    } catch (err) {
      console.error('Facility application notification failed:', err);
    }
  }

  private async notifyAdmins(
    titleEn: string,
    titleAm: string,
    bodyEn: string,
    bodyAm: string
  ) {
    const adminIds = await this.repo.listSystemAdminUserIds();
    for (const adminId of adminIds) {
      await this.notify(adminId, titleEn, titleAm, bodyEn, bodyAm);
    }
  }

  private async audit(input: {
    actorUserId?: string | null;
    actorRole: ActorRole;
    action: string;
    entityType: string;
    entityId?: string | null;
    description: string;
    previousStatus?: string | null;
    newStatus?: string | null;
    facilityId?: string | null;
    applicationId?: string | null;
    metadata?: Record<string, unknown>;
  }) {
    await this.repo.insertAudit(input);
  }

  private normalizePatch(
    patch: FacilityApplicationPatch
  ): FacilityApplicationPatch {
    const out: FacilityApplicationPatch = { ...patch };
    const emailRe = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (out.officialEmail?.trim()) {
      out.officialEmail = out.officialEmail.trim().toLowerCase();
      if (!emailRe.test(out.officialEmail)) {
        throw new AppError(400, 'Invalid official email address', 'INVALID_EMAIL');
      }
    }
    if (out.representativeEmail?.trim()) {
      out.representativeEmail = out.representativeEmail.trim().toLowerCase();
      if (!emailRe.test(out.representativeEmail)) {
        throw new AppError(
          400,
          'Invalid representative email address',
          'INVALID_EMAIL'
        );
      }
    }
    for (const key of ['officialPhone', 'alternatePhone', 'representativePhone'] as const) {
      const value = out[key];
      if (value?.trim()) {
        const normalized = normalizeEthiopianPhone(value);
        if (!normalized) {
          throw new AppError(400, 'Invalid Ethiopian phone number', 'INVALID_PHONE');
        }
        out[key] = normalized;
      }
    }
    if (out.licenseNumber?.trim()) out.licenseNumber = out.licenseNumber.trim();
    if (out.registrationNumber?.trim()) {
      out.registrationNumber = out.registrationNumber.trim();
    }
    return out;
  }

  private async assertNoLiveDuplicate(
    licenseNumber: string | null | undefined,
    registrationNumber: string | null | undefined,
    excludeApplicationId?: string
  ) {
    if (licenseNumber?.trim()) {
      const byLicense = await this.repo.findLiveApplicationByLicenseNumber(
        licenseNumber.trim(),
        excludeApplicationId
      );
      if (byLicense) {
        throw new AppError(
          409,
          'An application with this license number already exists',
          'DUPLICATE_APPLICATION'
        );
      }
    }
    if (registrationNumber?.trim()) {
      const byRegistration =
        await this.repo.findLiveApplicationByRegistrationNumber(
          registrationNumber.trim(),
          excludeApplicationId
        );
      if (byRegistration) {
        throw new AppError(
          409,
          'An application with this registration number already exists',
          'DUPLICATE_APPLICATION'
        );
      }
    }
  }

  private async getOwnedApplication(userId: string, applicationId: string) {
    const app = await this.repo.findApplicationById(applicationId);
    if (!app || app.applicantUserId !== userId) {
      throw new AppError(404, 'Facility application not found', 'APPLICATION_NOT_FOUND');
    }
    return app;
  }

  private async getApplicationOr404(applicationId: string) {
    const app = await this.repo.findApplicationById(applicationId);
    if (!app) {
      throw new AppError(404, 'Facility application not found', 'APPLICATION_NOT_FOUND');
    }
    return app;
  }

  private assertEditable(app: FacilityApplicationRecord) {
    if (app.status !== 'DRAFT' && app.status !== 'ADDITIONAL_INFO_REQUIRED') {
      throw new AppError(
        409,
        'This application is locked in its current status',
        'APPLICATION_LOCKED'
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Applicant operations
  // ---------------------------------------------------------------------------

  async createApplication(
    applicantUserId: string,
    input: Omit<
      FacilityApplicationCreateInput,
      'applicationReference' | 'applicantUserId'
    >
  ) {
    if (!input.facilityName?.trim()) {
      throw new AppError(400, 'Facility name is required', 'VALIDATION_FAILED');
    }
    const normalized = this.normalizePatch(input);
    await this.assertNoLiveDuplicate(
      normalized.licenseNumber,
      normalized.registrationNumber
    );

    let created: FacilityApplicationRecord | null = null;
    for (let attempt = 0; attempt < 3 && !created; attempt++) {
      try {
        created = await this.repo.createApplication({
          ...normalized,
          applicationReference: applicationReference(),
          applicantUserId,
          facilityName: input.facilityName.trim(),
        });
      } catch (err) {
        if (!isUniqueViolation(err) || attempt === 2) throw err;
      }
    }
    const application = created!;
    await this.audit({
      actorUserId: applicantUserId,
      actorRole: 'APPLICANT',
      action: 'APPLICATION_CREATED',
      entityType: 'facility_application',
      entityId: application.applicationId,
      description: `Facility registration application ${application.applicationReference} created as draft`,
      newStatus: application.status,
      applicationId: application.applicationId,
    });
    return application;
  }

  async listOwnApplications(userId: string) {
    return this.repo.listApplicationsByApplicant(userId);
  }

  async getOwnApplication(userId: string, applicationId: string) {
    return this.getOwnedApplication(userId, applicationId);
  }

  async updateOwnApplication(
    userId: string,
    applicationId: string,
    patch: FacilityApplicationPatch
  ) {
    const app = await this.getOwnedApplication(userId, applicationId);
    this.assertEditable(app);
    const normalized = this.normalizePatch(patch);
    await this.assertNoLiveDuplicate(
      normalized.licenseNumber,
      normalized.registrationNumber,
      applicationId
    );
    const updated = await this.repo.updateApplication(applicationId, normalized);
    if (!updated) {
      throw new AppError(404, 'Facility application not found', 'APPLICATION_NOT_FOUND');
    }
    if (Object.keys(normalized).length > 0) {
      await this.audit({
        actorUserId: userId,
        actorRole: 'APPLICANT',
        action: 'APPLICATION_UPDATED',
        entityType: 'facility_application',
        entityId: applicationId,
        description: `Facility registration application ${updated.applicationReference} updated`,
        previousStatus: app.status,
        newStatus: updated.status,
        applicationId,
      });
    }
    return updated;
  }

  private validateSubmittable(app: FacilityApplicationRecord) {
    const missing: string[] = [];
    if (!app.facilityName?.trim()) missing.push('facility name');
    if (!app.facilityType?.trim()) missing.push('facility type');
    if (!app.licenseNumber?.trim()) missing.push('operating license number');
    if (!app.officialEmail?.trim()) missing.push('official email');
    if (!app.officialPhone?.trim()) missing.push('official phone');
    if (!app.city?.trim()) missing.push('city');
    if (!app.streetAddress?.trim()) missing.push('street address');
    if (!app.representativeFullName?.trim()) missing.push('representative full name');
    if (!app.representativePhone?.trim()) missing.push('representative phone');
    if (!app.representativeEmail?.trim()) missing.push('representative email');
    if (!app.representativeAuthorizationConfirmed) {
      missing.push('representative authorization confirmation');
    }
    if (!app.submissionConfirmed) {
      missing.push('submission accuracy confirmation');
    }
    if (missing.length > 0) {
      throw new AppError(
        400,
        `Application is incomplete. Missing: ${missing.join(', ')}`,
        'APPLICATION_INCOMPLETE'
      );
    }
  }

  async submitApplication(userId: string, applicationId: string) {
    const app = await this.getOwnedApplication(userId, applicationId);
    if (app.status !== 'DRAFT' && app.status !== 'ADDITIONAL_INFO_REQUIRED') {
      throw new AppError(
        409,
        'Only draft or correction-requested applications can be submitted',
        'INVALID_TRANSITION'
      );
    }
    this.validateSubmittable(app);
    const documents = await this.repo.listDocuments(applicationId, true);
    const missingDocs = REQUIRED_DOCUMENT_TYPES.filter(
      (type) => !documents.some((d) => d.documentType === type)
    );
    if (missingDocs.length > 0) {
      throw new AppError(
        400,
        `Required documents are missing: ${missingDocs.join(', ')}`,
        'REQUIRED_DOCUMENTS_MISSING'
      );
    }
    await this.assertNoLiveDuplicate(
      app.licenseNumber,
      app.registrationNumber,
      applicationId
    );

    const isResubmit = app.status === 'ADDITIONAL_INFO_REQUIRED';
    const updated = await this.repo.updateApplicationStatus(
      applicationId,
      'SUBMITTED',
      { submittedAt: new Date(), infoRequestMessage: null }
    );
    if (!updated) {
      throw new AppError(404, 'Facility application not found', 'APPLICATION_NOT_FOUND');
    }
    await this.audit({
      actorUserId: userId,
      actorRole: 'APPLICANT',
      action: isResubmit ? 'APPLICATION_RESUBMITTED' : 'APPLICATION_SUBMITTED',
      entityType: 'facility_application',
      entityId: applicationId,
      description: isResubmit
        ? `Facility registration application ${app.applicationReference} resubmitted`
        : `Facility registration application ${app.applicationReference} submitted`,
      previousStatus: app.status,
      newStatus: 'SUBMITTED',
      applicationId,
    });
    await this.notify(
      userId,
      'Application submitted',
      'ማመልከቻው ገብቷል',
      `Your facility registration application ${app.applicationReference} for ${app.facilityName} has been submitted for review.`,
      `የ${app.facilityName} ተቋም ምዝገባ ማመልከቻዎ ${app.applicationReference} ለግምገማ ገብቷል።`
    );
    await this.notifyAdmins(
      'New facility application',
      'አዲስ ተቋም ማመልከቻ',
      `Facility registration application ${app.applicationReference} (${app.facilityName}) was submitted and is ready for review.`,
      `የተቋም ምዝገባ ማመልከቻ ${app.applicationReference} (${app.facilityName}) ገብቷል እና ለግምገማ ዝግጁ ነው።`
    );
    return updated;
  }

  async uploadDocument(
    userId: string,
    applicationId: string,
    input: {
      documentType: FacilityDocumentType;
      fileName: string;
      mimeType: string;
      dataBase64: string;
    }
  ) {
    const app = await this.getOwnedApplication(userId, applicationId);
    this.assertEditable(app);

    const cleanBase64 = input.dataBase64.replace(
      /^data:[^;]+;base64,/,
      ''
    );
    const buffer = Buffer.from(cleanBase64, 'base64');
    const validated = validateFacilityDocumentBuffer(input.mimeType, buffer);
    if (!validated) {
      throw new AppError(
        400,
        'Document must be a valid PDF or image (JPEG, PNG, WebP) up to 8 MB',
        'INVALID_DOCUMENT'
      );
    }

    const replaced = await this.repo.markCurrentDocumentsReplaced(
      applicationId,
      input.documentType
    );
    const documentId = crypto.randomUUID();
    const storagePath = writeFacilityDocument(
      applicationId,
      documentId,
      validated.extension,
      buffer
    );
    const document = await this.repo.createDocument({
      applicationId,
      documentType: input.documentType,
      fileName: input.fileName,
      mimeType: validated.mimeType,
      fileSize: buffer.length,
      storagePath,
      isRequired: REQUIRED_DOCUMENT_TYPES.includes(input.documentType),
      replacedFromId: replaced?.documentId ?? null,
      uploadedBy: userId,
    });

    await this.audit({
      actorUserId: userId,
      actorRole: 'APPLICANT',
      action: replaced ? 'DOCUMENT_REPLACED' : 'DOCUMENT_UPLOADED',
      entityType: 'facility_application_document',
      entityId: document.documentId,
      description: replaced
        ? `Document ${input.fileName} replaced previous ${input.documentType} upload`
        : `Document ${input.fileName} uploaded (${input.documentType})`,
      applicationId,
      metadata: { documentType: input.documentType, fileName: input.fileName },
    });
    return document;
  }

  async listDocumentsForActor(
    actor: { userId: string; role: string },
    applicationId: string,
    currentOnly: boolean
  ) {
    if (actor.role === 'SYSTEM_ADMIN') {
      await this.getApplicationOr404(applicationId);
    } else {
      await this.getOwnedApplication(actor.userId, applicationId);
    }
    return this.repo.listDocuments(applicationId, currentOnly);
  }

  async downloadDocument(
    actor: { userId: string; role: string },
    applicationId: string,
    documentId: string
  ): Promise<{ buffer: Buffer; mimeType: string; fileName: string }> {
    const app =
      actor.role === 'SYSTEM_ADMIN'
        ? await this.getApplicationOr404(applicationId)
        : await this.getOwnedApplication(actor.userId, applicationId);
    const document = await this.repo.findDocumentById(documentId);
    if (!document || document.applicationId !== app.applicationId) {
      throw new AppError(404, 'Document not found', 'DOCUMENT_NOT_FOUND');
    }
    return {
      buffer: readFacilityDocument(document.storagePath),
      mimeType: document.mimeType,
      fileName: document.fileName,
    };
  }

  // ---------------------------------------------------------------------------
  // System administrator operations
  // ---------------------------------------------------------------------------

  async listApplicationsForAdmin(filter: FacilityApplicationAdminFilter) {
    return this.repo.listApplicationsForAdmin(filter);
  }

  async getApplicationStats() {
    return this.repo.getApplicationStats();
  }

  async getApplicationForAdmin(applicationId: string) {
    return this.getApplicationOr404(applicationId);
  }

  async startReview(adminUserId: string, applicationId: string) {
    const app = await this.getApplicationOr404(applicationId);
    if (app.status === 'UNDER_REVIEW') return app;
    if (app.status !== 'SUBMITTED') {
      throw new AppError(
        409,
        'Only submitted applications can move under review',
        'INVALID_TRANSITION'
      );
    }
    const updated = await this.repo.updateApplicationStatus(
      applicationId,
      'UNDER_REVIEW',
      { reviewedBy: adminUserId, reviewedAt: new Date() }
    );
    await this.audit({
      actorUserId: adminUserId,
      actorRole: 'SYSTEM_ADMIN',
      action: 'APPLICATION_REVIEW_STARTED',
      entityType: 'facility_application',
      entityId: applicationId,
      description: `Review started for facility application ${app.applicationReference}`,
      previousStatus: app.status,
      newStatus: 'UNDER_REVIEW',
      applicationId,
    });
    await this.notify(
      app.applicantUserId,
      'Application under review',
      'ማመልከቻው በግምገማ ላይ ነው',
      `Your facility registration application ${app.applicationReference} is now under review.`,
      `የተቋም ምዝገባ ማመልከቻዎ ${app.applicationReference} አሁን በግምገማ ላይ ነው።`
    );
    return updated!;
  }

  private async ensureUnderReview(
    adminUserId: string,
    app: FacilityApplicationRecord
  ): Promise<FacilityApplicationRecord> {
    if (app.status === 'UNDER_REVIEW') return app;
    const updated = await this.repo.updateApplicationStatus(
      app.applicationId,
      'UNDER_REVIEW',
      { reviewedBy: adminUserId, reviewedAt: new Date() }
    );
    await this.audit({
      actorUserId: adminUserId,
      actorRole: 'SYSTEM_ADMIN',
      action: 'APPLICATION_REVIEW_STARTED',
      entityType: 'facility_application',
      entityId: app.applicationId,
      description: `Review started for facility application ${app.applicationReference}`,
      previousStatus: app.status,
      newStatus: 'UNDER_REVIEW',
      applicationId: app.applicationId,
    });
    return updated ?? app;
  }

  async verifyDocument(
    adminUserId: string,
    applicationId: string,
    documentId: string,
    status: DocumentVerificationStatus,
    notes?: string | null
  ) {
    const app = await this.getApplicationOr404(applicationId);
    if (app.status !== 'SUBMITTED' && app.status !== 'UNDER_REVIEW') {
      throw new AppError(
        409,
        'Documents can only be verified while the application is in review',
        'INVALID_TRANSITION'
      );
    }
    const document = await this.repo.findDocumentById(documentId);
    if (!document || document.applicationId !== applicationId) {
      throw new AppError(404, 'Document not found', 'DOCUMENT_NOT_FOUND');
    }
    if (!document.isCurrent) {
      throw new AppError(
        409,
        'This document has been replaced and can no longer be verified',
        'DOCUMENT_REPLACED'
      );
    }
    const updated = await this.repo.updateDocumentVerification(
      documentId,
      status,
      notes?.trim() || null,
      adminUserId
    );
    await this.ensureUnderReview(adminUserId, app);

    const actionByStatus: Record<DocumentVerificationStatus, string> = {
      PENDING: 'DOCUMENT_VERIFICATION_PENDING',
      VERIFIED: 'DOCUMENT_VERIFIED',
      INVALID: 'DOCUMENT_MARKED_INVALID',
      EXPIRED: 'DOCUMENT_MARKED_EXPIRED',
      INFO_REQUIRED: 'DOCUMENT_INFO_REQUESTED',
    };
    await this.audit({
      actorUserId: adminUserId,
      actorRole: 'SYSTEM_ADMIN',
      action: actionByStatus[status],
      entityType: 'facility_application_document',
      entityId: documentId,
      description: `Document ${document.fileName} marked ${status}${notes ? `: ${notes}` : ''}`,
      newStatus: status,
      applicationId,
      metadata: { documentType: document.documentType, fileName: document.fileName },
    });

    if (status === 'INVALID' || status === 'EXPIRED' || status === 'INFO_REQUIRED') {
      await this.notify(
        app.applicantUserId,
        'Document review update',
        'የሰነድ ግምገማ ዝማኔ',
        `Your document "${document.fileName}" for application ${app.applicationReference} requires attention (${status}).${notes ? ` Note: ${notes}` : ''}`,
        `ለማመልከቻ ${app.applicationReference} የሰነድዎ "${document.fileName}" ትኩረት ይፈልጋል (${status})።${notes ? ` ማስታወሻ፡ ${notes}` : ''}`
      );
    }
    return updated!;
  }

  async requestAdditionalInfo(
    adminUserId: string,
    applicationId: string,
    input: { message: string; documentIds?: string[] }
  ) {
    const app = await this.getApplicationOr404(applicationId);
    if (app.status !== 'SUBMITTED' && app.status !== 'UNDER_REVIEW') {
      throw new AppError(
        409,
        'Additional information can only be requested during review',
        'INVALID_TRANSITION'
      );
    }
    const message = input.message.trim();
    if (message.length < 5) {
      throw new AppError(
        400,
        'Please explain what additional information is required',
        'VALIDATION_FAILED'
      );
    }
    for (const documentId of input.documentIds ?? []) {
      const doc = await this.repo.findDocumentById(documentId);
      if (doc && doc.applicationId === applicationId && doc.isCurrent) {
        await this.repo.updateDocumentVerification(
          documentId,
          'INFO_REQUIRED',
          message,
          adminUserId
        );
      }
    }
    const updated = await this.repo.updateApplicationStatus(
      applicationId,
      'ADDITIONAL_INFO_REQUIRED',
      {
        reviewedBy: adminUserId,
        reviewedAt: new Date(),
        infoRequestMessage: message,
      }
    );
    await this.audit({
      actorUserId: adminUserId,
      actorRole: 'SYSTEM_ADMIN',
      action: 'ADDITIONAL_INFO_REQUESTED',
      entityType: 'facility_application',
      entityId: applicationId,
      description: `Additional information requested for ${app.applicationReference}: ${message}`,
      previousStatus: app.status,
      newStatus: 'ADDITIONAL_INFO_REQUIRED',
      applicationId,
      metadata: { documentIds: input.documentIds ?? [] },
    });
    await this.notify(
      app.applicantUserId,
      'Additional information required',
      'ተጨማሪ መረጃ ይፈልጋል',
      `Additional information is required for your facility application ${app.applicationReference}: ${message}`,
      `ለተቋም ማመልከቻዎ ${app.applicationReference} ተጨማሪ መረጃ ይፈልጋል፡ ${message}`
    );
    return updated!;
  }

  async rejectApplication(
    adminUserId: string,
    applicationId: string,
    reason: string
  ) {
    const app = await this.getApplicationOr404(applicationId);
    if (
      app.status !== 'SUBMITTED' &&
      app.status !== 'UNDER_REVIEW' &&
      app.status !== 'ADDITIONAL_INFO_REQUIRED'
    ) {
      throw new AppError(
        409,
        'This application can no longer be rejected',
        'INVALID_TRANSITION'
      );
    }
    const cleanReason = reason.trim();
    if (cleanReason.length < 5) {
      throw new AppError(400, 'A rejection reason is required', 'VALIDATION_FAILED');
    }
    const updated = await this.repo.updateApplicationStatus(
      applicationId,
      'REJECTED',
      {
        reviewedBy: adminUserId,
        reviewedAt: new Date(),
        rejectedBy: adminUserId,
        rejectedAt: new Date(),
        rejectionReason: cleanReason,
      }
    );
    await this.audit({
      actorUserId: adminUserId,
      actorRole: 'SYSTEM_ADMIN',
      action: 'APPLICATION_REJECTED',
      entityType: 'facility_application',
      entityId: applicationId,
      description: `Facility application ${app.applicationReference} rejected: ${cleanReason}`,
      previousStatus: app.status,
      newStatus: 'REJECTED',
      applicationId,
      metadata: { rejectionReason: cleanReason },
    });
    await this.notify(
      app.applicantUserId,
      'Application rejected',
      'ማመልከቻው ውድቅ ተደርጓል',
      `Your facility registration application ${app.applicationReference} was rejected. Reason: ${cleanReason}`,
      `የተቋም ምዝገባ ማመልከቻዎ ${app.applicationReference} ውድቅ ተደርጓል። ምክንያት፡ ${cleanReason}`
    );
    return updated!;
  }

  async approveApplication(adminUserId: string, applicationId: string) {
    const app = await this.getApplicationOr404(applicationId);
    if (app.status !== 'SUBMITTED' && app.status !== 'UNDER_REVIEW') {
      throw new AppError(
        409,
        'Only applications in review can be approved',
        'INVALID_TRANSITION'
      );
    }
    const documents = await this.repo.listDocuments(applicationId, true);
    const required = documents.filter((d) => d.isRequired);
    const missing = REQUIRED_DOCUMENT_TYPES.filter(
      (type) => !required.some((d) => d.documentType === type)
    );
    const unverified = required.filter((d) => d.verificationStatus !== 'VERIFIED');
    if (missing.length > 0 || unverified.length > 0) {
      throw new AppError(
        409,
        'All required documents must be verified before approval',
        'REQUIRED_DOCUMENTS_UNVERIFIED'
      );
    }
    if (app.licenseNumber?.trim()) {
      const existingFacility = await this.repo.findFacilityIdByLicenseNumber(
        app.licenseNumber
      );
      if (existingFacility) {
        throw new AppError(
          409,
          'An active facility with this license number already exists',
          'DUPLICATE_FACILITY'
        );
      }
    }
    await this.assertNoLiveDuplicate(
      app.licenseNumber,
      app.registrationNumber,
      applicationId
    );
    const invitedEmail = app.representativeEmail?.trim().toLowerCase();
    if (!invitedEmail) {
      throw new AppError(
        400,
        'Representative email is required to issue the administrator invitation',
        'VALIDATION_FAILED'
      );
    }

    const rawToken = crypto.randomBytes(32).toString('base64url');
    const expiresAt = new Date(Date.now() + INVITATION_TTL_MS);
    let result: { facilityId: string; invitationId: string };
    try {
      result = await this.repo.approveApplication({
        applicationId,
        adminUserId,
        invitation: {
          invitedEmail,
          tokenHash: hashSha256(rawToken),
          expiresAt,
        },
      });
    } catch (err) {
      if (isUniqueViolation(err)) {
        throw new AppError(
          409,
          'An active facility with this license number already exists',
          'DUPLICATE_FACILITY'
        );
      }
      throw err;
    }

    await this.notify(
      app.applicantUserId,
      'Application approved',
      'ማመልከቻው ጸድቋል',
      `Congratulations! Your facility ${app.facilityName} has been approved and activated on MediConnect. A facility administrator invitation was sent to ${invitedEmail}.`,
      `እንኳን ደስ አለዎት! የተቋምዎ ${app.facilityName} ጸድቋል እና በMediConnect ላይ ተሠርቷል። የተቋም አስተዳዳሪ ጥሪ ወደ ${invitedEmail} ተልኳል።`
    );

    return {
      applicationId,
      facilityId: result.facilityId,
      invitationId: result.invitationId,
      invitedEmail,
      invitationToken: rawToken,
      invitationExpiresAt: expiresAt,
    };
  }

  async listAudit(filter: {
    applicationId?: string;
    facilityId?: string;
    limit: number;
  }) {
    return this.repo.listAudit({
      ...filter,
      limit: Math.min(Math.max(filter.limit, 1), 200),
    });
  }

  // ---------------------------------------------------------------------------
  // Invitations
  // ---------------------------------------------------------------------------

  private async resolveInvitation(rawToken: string) {
    const invitation = await this.repo.findInvitationByTokenHash(
      hashSha256(rawToken.trim())
    );
    if (!invitation) {
      throw new AppError(404, 'Invitation not found', 'INVALID_TOKEN');
    }
    if (invitation.status === 'ACCEPTED') {
      throw new AppError(409, 'This invitation has already been accepted', 'ALREADY_ACCEPTED');
    }
    if (invitation.status === 'REVOKED') {
      throw new AppError(403, 'This invitation has been revoked', 'INVITATION_REVOKED');
    }
    if (invitation.status === 'EXPIRED' || invitation.expiresAt.getTime() < Date.now()) {
      if (invitation.status === 'PENDING') {
        await this.repo.expireInvitation(invitation.invitationId);
      }
      throw new AppError(403, 'This invitation has expired', 'TOKEN_EXPIRED');
    }
    return invitation;
  }

  async listInvitationsForApplication(applicationId: string) {
    await this.getApplicationOr404(applicationId);
    return this.repo.listInvitationsForApplication(applicationId);
  }

  async resendInvitation(adminUserId: string, applicationId: string) {
    const app = await this.getApplicationOr404(applicationId);
    if (app.status !== 'APPROVED' || !app.facilityId) {
      throw new AppError(
        409,
        'Invitations can only be issued for approved facilities',
        'INVALID_TRANSITION'
      );
    }
    const invitedEmail = app.representativeEmail?.trim().toLowerCase();
    if (!invitedEmail) {
      throw new AppError(400, 'Representative email is missing', 'VALIDATION_FAILED');
    }
    await this.repo.revokePendingInvitations(app.facilityId, invitedEmail);
    const rawToken = crypto.randomBytes(32).toString('base64url');
    const expiresAt = new Date(Date.now() + INVITATION_TTL_MS);
    const invitation = await this.repo.createInvitation({
      facilityId: app.facilityId,
      applicationId,
      invitedEmail,
      invitedBy: adminUserId,
      tokenHash: hashSha256(rawToken),
      expiresAt,
    });
    await this.audit({
      actorUserId: adminUserId,
      actorRole: 'SYSTEM_ADMIN',
      action: 'INVITATION_RESENT',
      entityType: 'facility_invitation',
      entityId: invitation.invitationId,
      description: `Facility administrator invitation resent to ${invitedEmail}`,
      facilityId: app.facilityId,
      applicationId,
      metadata: { invitedEmail },
    });
    return { invitation, invitationToken: rawToken };
  }

  async revokeInvitation(
    adminUserId: string,
    applicationId: string,
    invitationId: string
  ) {
    const invitation = await this.repo.findInvitationById(invitationId);
    if (!invitation || invitation.applicationId !== applicationId) {
      throw new AppError(404, 'Invitation not found', 'INVITATION_NOT_FOUND');
    }
    const revoked = await this.repo.revokeInvitation(invitationId);
    if (!revoked) {
      throw new AppError(
        409,
        'Only pending invitations can be revoked',
        'INVALID_TRANSITION'
      );
    }
    await this.audit({
      actorUserId: adminUserId,
      actorRole: 'SYSTEM_ADMIN',
      action: 'INVITATION_REVOKED',
      entityType: 'facility_invitation',
      entityId: invitationId,
      description: `Facility administrator invitation for ${invitation.invitedEmail} revoked`,
      facilityId: invitation.facilityId,
      applicationId,
      metadata: { invitedEmail: invitation.invitedEmail },
    });
    return { revoked: true };
  }

  async previewInvitation(rawToken: string) {
    const invitation = await this.resolveInvitation(rawToken);
    return {
      invitationId: invitation.invitationId,
      facilityId: invitation.facilityId,
      invitedEmail: invitation.invitedEmail,
      expiresAt: invitation.expiresAt,
    };
  }

  private async issueTokens(user: {
    userId: string;
    email: string;
    role: UserRole;
  }) {
    const accessToken = signAccessToken({
      sub: user.userId,
      role: user.role,
      email: user.email,
    });
    const tokenId = crypto.randomUUID();
    const refreshToken = signRefreshToken({ sub: user.userId, jti: tokenId });
    await this.authRepo.saveRefreshToken({
      tokenId,
      userId: user.userId,
      tokenHash: hashSha256(refreshToken),
      expiresAt: new Date(
        Date.now() + REFRESH_EXPIRY_DAYS * 24 * 60 * 60_000
      ),
    });
    return { accessToken, refreshToken };
  }

  async acceptInvitation(
    rawToken: string,
    mode:
      | { kind: 'link'; userId: string }
      | {
          kind: 'signup';
          fullName: string;
          phone: string;
          password: string;
          title?: string;
        }
  ) {
    const invitation = await this.resolveInvitation(rawToken);

    if (mode.kind === 'link') {
      const user = await this.authRepo.findUserById(mode.userId);
      if (!user) {
        throw new AppError(404, 'Account not found', 'USER_NOT_FOUND');
      }
      if (user.email.toLowerCase() !== invitation.invitedEmail.toLowerCase()) {
        throw new AppError(
          403,
          'This invitation was issued for a different email address',
          'EMAIL_MISMATCH'
        );
      }
      if (user.role === 'SYSTEM_ADMIN' || user.role === 'DOCTOR') {
        throw new AppError(
          403,
          'This account cannot be linked as a facility administrator',
          'LINK_NOT_ALLOWED'
        );
      }
      try {
        await this.repo.acceptInvitationLinkUser({
          invitationId: invitation.invitationId,
          userId: user.userId,
        });
      } catch (err) {
        if (isUniqueViolation(err)) {
          throw new AppError(
            409,
            'This account is already assigned to a facility',
            'ALREADY_ASSOCIATED'
          );
        }
        throw err;
      }
      await this.audit({
        actorUserId: user.userId,
        actorRole: 'FACILITY_ADMIN',
        action: 'FACILITY_ADMIN_ASSOCIATED',
        entityType: 'facility_invitation',
        entityId: invitation.invitationId,
        description: 'Existing account linked as facility administrator',
        facilityId: invitation.facilityId,
        applicationId: invitation.applicationId,
        metadata: { userId: user.userId, linked: true },
      });
      const tokens = await this.issueTokens({
        userId: user.userId,
        email: user.email,
        role: 'FACILITY_ADMIN',
      });
      return {
        userId: user.userId,
        facilityId: invitation.facilityId,
        role: 'FACILITY_ADMIN' as const,
        ...tokens,
      };
    }

    const email = invitation.invitedEmail.toLowerCase();
    const existingEmail = await this.authRepo.findUserByEmail(email);
    if (existingEmail) {
      throw new AppError(
        409,
        'An account with this email already exists. Sign in and accept the invitation instead.',
        'EMAIL_EXISTS'
      );
    }
    const phoneE164 = normalizeEthiopianPhone(mode.phone);
    if (!phoneE164) {
      throw new AppError(400, 'Invalid Ethiopian phone number', 'INVALID_PHONE');
    }
    const existingPhone = await this.authRepo.findUserByPhone(phoneE164);
    if (existingPhone) {
      throw new AppError(409, 'Phone number is already registered', 'PHONE_EXISTS');
    }

    let accepted: { userId: string };
    try {
      accepted = await this.repo.acceptInvitationNewUser({
        invitationId: invitation.invitationId,
        fullName: mode.fullName.trim(),
        title: mode.title?.trim() || null,
        phoneE164,
        passwordHash: await hashPassword(mode.password),
      });
    } catch (err) {
      if (isUniqueViolation(err)) {
        throw new AppError(
          409,
          'An account with this email or phone already exists',
          'EMAIL_EXISTS'
        );
      }
      throw err;
    }
    await this.audit({
      actorUserId: accepted.userId,
      actorRole: 'FACILITY_ADMIN',
      action: 'FACILITY_ADMIN_ASSOCIATED',
      entityType: 'facility_invitation',
      entityId: invitation.invitationId,
      description: 'New facility administrator account created from invitation',
      facilityId: invitation.facilityId,
      applicationId: invitation.applicationId,
      metadata: { userId: accepted.userId, linked: false },
    });
    const tokens = await this.issueTokens({
      userId: accepted.userId,
      email,
      role: 'FACILITY_ADMIN',
    });
    return {
      userId: accepted.userId,
      facilityId: invitation.facilityId,
      role: 'FACILITY_ADMIN' as const,
      ...tokens,
    };
  }
}

export type { FacilityApplicationDocumentRecord };
