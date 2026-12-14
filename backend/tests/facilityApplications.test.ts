import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import request from 'supertest';
import { createApp } from '../src/app';
import { AuthRepository, UserRecord } from '../src/repositories/auth.repository';
import {
  DocumentVerificationStatus,
  FacilityApplicationAdminFilter,
  FacilityApplicationAuditRecord,
  FacilityApplicationCreateInput,
  FacilityApplicationDocumentRecord,
  FacilityApplicationPatch,
  FacilityApplicationRecord,
  FacilityApplicationRepository,
  FacilityApplicationStatus,
  FacilityDocumentType,
  FacilityInvitationRecord,
} from '../src/repositories/facilityApplication.repository';
import {
  NotificationRecord,
  NotificationRepository,
} from '../src/services/notification.service';
import { signAccessToken } from '../src/utils/crypto';

const ADMIN_ID = '11111111-1111-1111-1111-111111111111';
const APPLICANT_ID = '22222222-2222-2222-2222-222222222222';
const OTHER_ID = '33333333-3333-3333-3333-333333333333';

function tokenFor(userId: string, role: 'PATIENT' | 'APPLIER' | 'SYSTEM_ADMIN' | 'FACILITY_ADMIN') {
  return signAccessToken({
    sub: userId,
    role,
    email:
      role === 'SYSTEM_ADMIN'
        ? 'admin@example.et'
        : role === 'FACILITY_ADMIN'
          ? 'rep@example.et'
          : 'applicant@example.et',
  });
}

class InMemoryFacilityApplicationRepository
  implements FacilityApplicationRepository
{
  applications: FacilityApplicationRecord[] = [];
  documents: FacilityApplicationDocumentRecord[] = [];
  invitations: FacilityInvitationRecord[] = [];
  audits: FacilityApplicationAuditRecord[] = [];
  facilitiesByLicense = new Map<string, string>();
  staffByUser = new Map<string, string>();
  usersById = new Map<string, UserRecord>();

  private nextId() {
    return crypto.randomUUID();
  }

  async createApplication(input: FacilityApplicationCreateInput) {
    const now = new Date();
    const record: FacilityApplicationRecord = {
      applicationId: this.nextId(),
      applicationReference: input.applicationReference,
      applicantUserId: input.applicantUserId,
      facilityId: null,
      facilityName: input.facilityName,
      facilityNameAmharic: input.facilityNameAmharic ?? null,
      facilityType: input.facilityType ?? 'Hospital',
      description: input.description ?? null,
      registrationNumber: input.registrationNumber ?? null,
      licenseNumber: input.licenseNumber ?? null,
      licenseIssuingAuthority: input.licenseIssuingAuthority ?? null,
      yearEstablished: input.yearEstablished ?? null,
      officialEmail: input.officialEmail ?? null,
      officialPhone: input.officialPhone ?? null,
      alternatePhone: input.alternatePhone ?? null,
      website: input.website ?? null,
      region: input.region ?? 'Addis Ababa',
      zone: input.zone ?? null,
      city: input.city ?? 'Addis Ababa',
      subCity: input.subCity ?? null,
      streetAddress: input.streetAddress ?? null,
      latitude: input.latitude ?? null,
      longitude: input.longitude ?? null,
      services: input.services ?? null,
      specialties: input.specialties ?? null,
      departments: input.departments ?? null,
      operatingHours: input.operatingHours ?? null,
      emergencyServices: input.emergencyServices ?? false,
      appointmentAvailability: input.appointmentAvailability ?? true,
      representativeFullName: input.representativeFullName ?? null,
      representativeTitle: input.representativeTitle ?? null,
      representativePhone: input.representativePhone ?? null,
      representativeEmail: input.representativeEmail ?? null,
      representativeAuthorizationConfirmed:
        input.representativeAuthorizationConfirmed ?? false,
      submissionConfirmed: input.submissionConfirmed ?? false,
      status: 'DRAFT',
      submittedAt: null,
      reviewedBy: null,
      reviewedAt: null,
      approvedBy: null,
      approvedAt: null,
      rejectedBy: null,
      rejectedAt: null,
      rejectionReason: null,
      infoRequestMessage: null,
      createdAt: now,
      updatedAt: now,
    };
    this.applications.push(record);
    return record;
  }

  async findApplicationById(id: string) {
    return this.applications.find((a) => a.applicationId === id) ?? null;
  }

  async findApplicationByReference(ref: string) {
    return this.applications.find((a) => a.applicationReference === ref) ?? null;
  }

  async updateApplication(id: string, patch: FacilityApplicationPatch) {
    const app = await this.findApplicationById(id);
    if (!app) return null;
    Object.assign(app, patch, { updatedAt: new Date() });
    return app;
  }

  async updateApplicationStatus(
    id: string,
    status: FacilityApplicationStatus,
    fields: {
      submittedAt?: Date;
      reviewedBy?: string;
      reviewedAt?: Date;
      approvedBy?: string;
      approvedAt?: Date;
      rejectedBy?: string;
      rejectedAt?: Date;
      rejectionReason?: string | null;
      infoRequestMessage?: string | null;
      facilityId?: string;
    } = {}
  ) {
    const app = await this.findApplicationById(id);
    if (!app) return null;
    app.status = status;
    if (fields.submittedAt) app.submittedAt = fields.submittedAt;
    if (fields.reviewedBy) app.reviewedBy = fields.reviewedBy;
    if (fields.reviewedAt) app.reviewedAt = fields.reviewedAt;
    if (fields.approvedBy) app.approvedBy = fields.approvedBy;
    if (fields.approvedAt) app.approvedAt = fields.approvedAt;
    if (fields.rejectedBy) app.rejectedBy = fields.rejectedBy;
    if (fields.rejectedAt) app.rejectedAt = fields.rejectedAt;
    if (fields.rejectionReason !== undefined) {
      app.rejectionReason = fields.rejectionReason;
    }
    if (fields.infoRequestMessage !== undefined) {
      app.infoRequestMessage = fields.infoRequestMessage;
    }
    if (fields.facilityId) app.facilityId = fields.facilityId;
    app.updatedAt = new Date();
    return app;
  }

  async listApplicationsByApplicant(userId: string) {
    return this.applications
      .filter((a) => a.applicantUserId === userId)
      .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
  }

  async listApplicationsForAdmin(filter: FacilityApplicationAdminFilter) {
    let items = [...this.applications];
    if (filter.q) {
      const q = filter.q.toLowerCase();
      items = items.filter(
        (a) =>
          a.facilityName.toLowerCase().includes(q) ||
          a.applicationReference.toLowerCase().includes(q) ||
          (a.licenseNumber ?? '').toLowerCase().includes(q) ||
          (a.representativeFullName ?? '').toLowerCase().includes(q)
      );
    }
    if (filter.status) items = items.filter((a) => a.status === filter.status);
    if (filter.facilityType) {
      items = items.filter((a) => a.facilityType === filter.facilityType);
    }
    const total = items.length;
    const start = (filter.page - 1) * filter.limit;
    const pageItems = items
      .slice(start, start + filter.limit)
      .map((app) => {
        const docs = this.documents.filter(
          (d) => d.applicationId === app.applicationId && d.isCurrent
        );
        return {
          ...app,
          requiredDocumentCount: docs.filter((d) => d.isRequired).length,
          verifiedDocumentCount: docs.filter(
            (d) => d.isRequired && d.verificationStatus === 'VERIFIED'
          ).length,
          pendingDocumentCount: docs.filter(
            (d) => d.verificationStatus === 'PENDING'
          ).length,
        };
      });
    return { items: pageItems, total };
  }

  async getApplicationStats() {
    const count = (s: FacilityApplicationStatus) =>
      this.applications.filter((a) => a.status === s).length;
    return {
      total: this.applications.length,
      newCount: count('SUBMITTED'),
      submitted: count('SUBMITTED'),
      underReview: count('UNDER_REVIEW'),
      infoRequired: count('ADDITIONAL_INFO_REQUIRED'),
      approved: count('APPROVED'),
      rejected: count('REJECTED'),
      pendingDocuments: this.documents.filter(
        (d) => d.isCurrent && d.verificationStatus === 'PENDING'
      ).length,
    };
  }

  async createDocument(input: {
    applicationId: string;
    documentType: FacilityDocumentType;
    fileName: string;
    mimeType: string;
    fileSize: number;
    storagePath: string;
    isRequired: boolean;
    replacedFromId?: string | null;
    uploadedBy: string;
  }) {
    const now = new Date();
    const record: FacilityApplicationDocumentRecord = {
      documentId: this.nextId(),
      applicationId: input.applicationId,
      documentType: input.documentType,
      fileName: input.fileName,
      mimeType: input.mimeType,
      fileSize: input.fileSize,
      storagePath: input.storagePath,
      isRequired: input.isRequired,
      isCurrent: true,
      replacedFromId: input.replacedFromId ?? null,
      verificationStatus: 'PENDING',
      verificationNotes: null,
      verifiedBy: null,
      verifiedAt: null,
      uploadedBy: input.uploadedBy,
      createdAt: now,
      updatedAt: now,
    };
    this.documents.push(record);
    return record;
  }

  async findDocumentById(id: string) {
    return this.documents.find((d) => d.documentId === id) ?? null;
  }

  async listDocuments(applicationId: string, currentOnly: boolean) {
    return this.documents
      .filter(
        (d) =>
          d.applicationId === applicationId && (!currentOnly || d.isCurrent)
      )
      .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
  }

  async markCurrentDocumentsReplaced(
    applicationId: string,
    documentType: FacilityDocumentType
  ) {
    const current = this.documents.find(
      (d) =>
        d.applicationId === applicationId &&
        d.documentType === documentType &&
        d.isCurrent
    );
    if (current) current.isCurrent = false;
    return current ?? null;
  }

  async updateDocumentVerification(
    id: string,
    status: DocumentVerificationStatus,
    notes: string | null,
    verifiedBy: string
  ) {
    const doc = await this.findDocumentById(id);
    if (!doc) return null;
    doc.verificationStatus = status;
    doc.verificationNotes = notes;
    doc.verifiedBy = verifiedBy;
    doc.verifiedAt = new Date();
    doc.updatedAt = new Date();
    return doc;
  }

  async findLiveApplicationByLicenseNumber(
    licenseNumber: string,
    excludeApplicationId?: string
  ) {
    return (
      this.applications.find(
        (a) =>
          a.licenseNumber?.toLowerCase() === licenseNumber.toLowerCase() &&
          a.status !== 'REJECTED' &&
          a.applicationId !== excludeApplicationId
      ) ?? null
    );
  }

  async findLiveApplicationByRegistrationNumber(
    registrationNumber: string,
    excludeApplicationId?: string
  ) {
    return (
      this.applications.find(
        (a) =>
          a.registrationNumber?.toLowerCase() ===
            registrationNumber.toLowerCase() &&
          a.status !== 'REJECTED' &&
          a.applicationId !== excludeApplicationId
      ) ?? null
    );
  }

  async findFacilityIdByLicenseNumber(licenseNumber: string) {
    return (
      this.facilitiesByLicense.get(licenseNumber.toLowerCase()) ?? null
    );
  }

  async approveApplication(input: {
    applicationId: string;
    adminUserId: string;
    invitation: { invitedEmail: string; tokenHash: string; expiresAt: Date };
  }) {
    const app = await this.findApplicationById(input.applicationId);
    assert.ok(app);
    const facilityId = this.nextId();
    app.status = 'APPROVED';
    app.facilityId = facilityId;
    app.approvedBy = input.adminUserId;
    app.approvedAt = new Date();
    if (app.licenseNumber) {
      this.facilitiesByLicense.set(
        app.licenseNumber.toLowerCase(),
        facilityId
      );
    }
    const invitation: FacilityInvitationRecord = {
      invitationId: this.nextId(),
      facilityId,
      applicationId: app.applicationId,
      invitedEmail: input.invitation.invitedEmail.toLowerCase(),
      invitedBy: input.adminUserId,
      tokenHash: input.invitation.tokenHash,
      status: 'PENDING',
      expiresAt: input.invitation.expiresAt,
      acceptedAt: null,
      acceptedUserId: null,
      revokedAt: null,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    this.invitations.push(invitation);
    await this.insertAudit({
      actorUserId: input.adminUserId,
      actorRole: 'SYSTEM_ADMIN',
      action: 'APPLICATION_APPROVED',
      entityType: 'facility_application',
      entityId: app.applicationId,
      description: `Facility application ${app.applicationReference} approved`,
      previousStatus: 'UNDER_REVIEW',
      newStatus: 'APPROVED',
      facilityId,
      applicationId: app.applicationId,
    });
    await this.insertAudit({
      actorUserId: input.adminUserId,
      actorRole: 'SYSTEM_ADMIN',
      action: 'FACILITY_ACTIVATED',
      entityType: 'facility',
      entityId: facilityId,
      description: 'Facility activated after approval',
      facilityId,
      applicationId: app.applicationId,
    });
    await this.insertAudit({
      actorUserId: input.adminUserId,
      actorRole: 'SYSTEM_ADMIN',
      action: 'INVITATION_CREATED',
      entityType: 'facility_invitation',
      entityId: invitation.invitationId,
      description: 'Facility administrator invitation created',
      facilityId,
      applicationId: app.applicationId,
    });
    return { facilityId, invitationId: invitation.invitationId };
  }

  async createInvitation(input: {
    facilityId: string;
    applicationId?: string | null;
    invitedEmail: string;
    invitedBy: string;
    tokenHash: string;
    expiresAt: Date;
  }) {
    const now = new Date();
    const record: FacilityInvitationRecord = {
      invitationId: this.nextId(),
      facilityId: input.facilityId,
      applicationId: input.applicationId ?? null,
      invitedEmail: input.invitedEmail.toLowerCase(),
      invitedBy: input.invitedBy,
      tokenHash: input.tokenHash,
      status: 'PENDING',
      expiresAt: input.expiresAt,
      acceptedAt: null,
      acceptedUserId: null,
      revokedAt: null,
      createdAt: now,
      updatedAt: now,
    };
    this.invitations.push(record);
    return record;
  }

  async findInvitationByTokenHash(tokenHash: string) {
    return this.invitations.find((i) => i.tokenHash === tokenHash) ?? null;
  }

  async findInvitationById(id: string) {
    return this.invitations.find((i) => i.invitationId === id) ?? null;
  }

  async listInvitationsForApplication(applicationId: string) {
    return this.invitations
      .filter((i) => i.applicationId === applicationId)
      .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
  }

  async revokePendingInvitations(facilityId: string, invitedEmail: string) {
    for (const inv of this.invitations) {
      if (
        inv.facilityId === facilityId &&
        inv.invitedEmail === invitedEmail.toLowerCase() &&
        inv.status === 'PENDING'
      ) {
        inv.status = 'REVOKED';
        inv.revokedAt = new Date();
      }
    }
  }

  async revokeInvitation(id: string) {
    const inv = await this.findInvitationById(id);
    if (!inv || inv.status !== 'PENDING') return false;
    inv.status = 'REVOKED';
    inv.revokedAt = new Date();
    return true;
  }

  async expireInvitation(id: string) {
    const inv = await this.findInvitationById(id);
    if (!inv || inv.status !== 'PENDING') return false;
    inv.status = 'EXPIRED';
    return true;
  }

  async acceptInvitationNewUser(input: {
    invitationId: string;
    fullName: string;
    title?: string | null;
    phoneE164: string;
    passwordHash: string;
  }) {
    const inv = await this.findInvitationById(input.invitationId);
    assert.ok(inv);
    const userId = this.nextId();
    const user: UserRecord = {
      userId,
      phoneE164: input.phoneE164,
      email: inv.invitedEmail,
      passwordHash: input.passwordHash,
      role: 'FACILITY_ADMIN',
      preferredLang: 'en',
      calendarPref: 'GC',
      isEmailVerified: true,
      isPhoneVerified: true,
      isActive: true,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    this.usersById.set(userId, user);
    this.staffByUser.set(userId, inv.facilityId);
    inv.status = 'ACCEPTED';
    inv.acceptedAt = new Date();
    inv.acceptedUserId = userId;
    await this.insertAudit({
      actorUserId: userId,
      actorRole: 'FACILITY_ADMIN',
      action: 'INVITATION_ACCEPTED',
      entityType: 'facility_invitation',
      entityId: inv.invitationId,
      description: 'Facility administrator invitation accepted (new account)',
      facilityId: inv.facilityId,
      applicationId: inv.applicationId,
    });
    return { userId };
  }

  async acceptInvitationLinkUser(input: {
    invitationId: string;
    userId: string;
  }) {
    const inv = await this.findInvitationById(input.invitationId);
    assert.ok(inv);
    if (this.staffByUser.has(input.userId)) {
      const err = new Error('duplicate') as Error & { code?: string };
      err.code = '23505';
      throw err;
    }
    const user = this.usersById.get(input.userId);
    if (user) user.role = 'FACILITY_ADMIN';
    this.staffByUser.set(input.userId, inv.facilityId);
    inv.status = 'ACCEPTED';
    inv.acceptedAt = new Date();
    inv.acceptedUserId = input.userId;
    await this.insertAudit({
      actorUserId: input.userId,
      actorRole: 'FACILITY_ADMIN',
      action: 'INVITATION_ACCEPTED',
      entityType: 'facility_invitation',
      entityId: inv.invitationId,
      description: 'Facility administrator invitation accepted (existing account linked)',
      facilityId: inv.facilityId,
      applicationId: inv.applicationId,
    });
    return { userId: input.userId };
  }

  async insertAudit(input: {
    actorUserId?: string | null;
    actorRole?: string | null;
    action: string;
    entityType: string;
    entityId?: string | null;
    description?: string | null;
    previousStatus?: string | null;
    newStatus?: string | null;
    facilityId?: string | null;
    applicationId?: string | null;
    metadata?: Record<string, unknown>;
  }) {
    this.audits.push({
      auditId: this.nextId(),
      actorUserId: input.actorUserId ?? null,
      actorRole: input.actorRole ?? null,
      action: input.action,
      entityType: input.entityType,
      entityId: input.entityId ?? null,
      description: input.description ?? null,
      previousStatus: input.previousStatus ?? null,
      newStatus: input.newStatus ?? null,
      facilityId: input.facilityId ?? null,
      applicationId: input.applicationId ?? null,
      metadata: input.metadata ?? {},
      createdAt: new Date(),
    });
  }

  async listAudit(filter: {
    applicationId?: string;
    facilityId?: string;
    limit: number;
  }) {
    return this.audits
      .filter(
        (a) =>
          (!filter.applicationId ||
            a.applicationId === filter.applicationId ||
            a.entityId === filter.applicationId) &&
          (!filter.facilityId ||
            a.facilityId === filter.facilityId ||
            a.entityId === filter.facilityId)
      )
      .slice(0, filter.limit);
  }

  async listSystemAdminUserIds() {
    return [ADMIN_ID];
  }
}

class InMemoryNotificationRepository implements NotificationRepository {
  records: NotificationRecord[] = [];

  async create(input: {
    recipientUserId: string;
    appointmentId?: string | null;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    channel: 'FCM' | 'IN_APP' | 'EMAIL' | 'SMS';
  }) {
    const record: NotificationRecord = {
      notificationId: crypto.randomUUID(),
      recipientUserId: input.recipientUserId,
      appointmentId: input.appointmentId ?? null,
      titleEn: input.titleEn,
      titleAm: input.titleAm,
      bodyEn: input.bodyEn,
      bodyAm: input.bodyAm,
      channel: input.channel,
      deliveryStatus: 'QUEUED',
      retryCount: 0,
      isRead: false,
      sentAt: null,
      createdAt: new Date(),
    };
    this.records.push(record);
    return record;
  }

  async updateDelivery() {}
  async listByUser(userId: string) {
    return this.records.filter((r) => r.recipientUserId === userId);
  }
  async markRead() {
    return true;
  }
}

class InMemoryAuthRepository implements Partial<AuthRepository> {
  users = new Map<string, UserRecord>();
  refreshTokens: unknown[] = [];

  constructor(private readonly appRepo: InMemoryFacilityApplicationRepository) {}

  async findUserByEmail(email: string) {
    const local = [...this.users.values()].find(
      (u) => u.email === email.toLowerCase()
    );
    if (local) return local;
    return [...this.appRepo.usersById.values()].find(
      (u) => u.email === email.toLowerCase()
    ) ?? null;
  }

  async findUserByPhone(phone: string) {
    return [...this.users.values()].find((u) => u.phoneE164 === phone) ?? null;
  }

  async findUserById(userId: string) {
    return (
      this.users.get(userId) ?? this.appRepo.usersById.get(userId) ?? null
    );
  }

  async saveRefreshToken(input: unknown) {
    this.refreshTokens.push(input);
  }

  async createPatientUser() {
    throw new Error('not implemented');
  }
  async markEmailVerified() {}
  async updatePasswordHash() {}
  async createOtp() {
    throw new Error('not implemented');
  }
  async findLatestOtp() {
    return null;
  }
  async incrementOtpAttempts() {}
  async markOtpUsed() {}
  async findRefreshToken() {
    return null;
  }
  async revokeRefreshToken() {}
  async revokeAllUserRefreshTokens() {}
}

function pdfBase64(text: string) {
  return Buffer.from(`%PDF-1.4 ${text}`).toString('base64');
}

function fullApplicationBody(licenseNumber: string) {
  return {
    facilityName: 'Selam Hospital',
    facilityType: 'Hospital',
    licenseNumber,
    licenseIssuingAuthority: 'EFDA',
    registrationNumber: `REG-${licenseNumber}`,
    officialEmail: 'info@selamhospital.et',
    officialPhone: '+251911223344',
    region: 'Addis Ababa',
    city: 'Addis Ababa',
    subCity: 'Bole',
    streetAddress: 'Airport Road, Bole',
    services: 'Cardiology, Pediatrics',
    departments: 'Cardiology, Pediatrics',
    operatingHours: 'Mon-Sun 00:00-24:00',
    representativeFullName: 'Selam Tesfaye',
    representativeTitle: 'Chief Executive Officer',
    representativePhone: '+251911223344',
    representativeEmail: 'rep@example.et',
    representativeAuthorizationConfirmed: true,
    submissionConfirmed: true,
  };
}

describe('Facility registration workflow', () => {
  function buildApp() {
    const appRepo = new InMemoryFacilityApplicationRepository();
    const authRepo = new InMemoryAuthRepository(appRepo);
    // Pre-seed an existing patient account for link-mode acceptance tests.
    appRepo.usersById.set(OTHER_ID, {
      userId: OTHER_ID,
      phoneE164: '+251977665544',
      email: 'rep@example.et',
      passwordHash: 'x',
      role: 'PATIENT',
      preferredLang: 'en',
      calendarPref: 'GC',
      isEmailVerified: true,
      isPhoneVerified: true,
      isActive: true,
      createdAt: new Date(),
      updatedAt: new Date(),
    });
    const app = createApp({
      facilityApplicationRepo: appRepo,
      authRepo: authRepo as unknown as AuthRepository,
      notificationRepo: new InMemoryNotificationRepository(),
    });
    return { app, appRepo, authRepo };
  }

  async function createSubmittedApplication(
    app: ReturnType<typeof createApp>,
    licenseNumber: string
  ) {
    const applicant = tokenFor(APPLICANT_ID, 'APPLIER');
    const created = await request(app)
      .post('/api/v1/facility-applications')
      .set('Authorization', `Bearer ${applicant}`)
      .send(fullApplicationBody(licenseNumber))
      .expect(201);
    const applicationId = created.body.applicationId as string;

    for (const [type, name] of [
      ['OPERATING_LICENSE', 'license.pdf'],
      ['REGISTRATION_CERTIFICATE', 'certificate.pdf'],
    ] as const) {
      await request(app)
        .post(`/api/v1/facility-applications/${applicationId}/documents`)
        .set('Authorization', `Bearer ${applicant}`)
        .send({
          documentType: type,
          fileName: name,
          mimeType: 'application/pdf',
          dataBase64: pdfBase64(name),
        })
        .expect(201);
    }

    await request(app)
      .post(`/api/v1/facility-applications/${applicationId}/submit`)
      .set('Authorization', `Bearer ${applicant}`)
      .send({})
      .expect(200);
    return { applicationId, applicant };
  }

  async function verifyAllDocuments(
    app: ReturnType<typeof createApp>,
    applicationId: string
  ) {
    const admin = tokenFor(ADMIN_ID, 'SYSTEM_ADMIN');
    const docs = await request(app)
      .get(`/api/v1/admin/facility-applications/${applicationId}/documents`)
      .set('Authorization', `Bearer ${admin}`)
      .expect(200);
    for (const doc of docs.body.items) {
      await request(app)
        .patch(
          `/api/v1/admin/facility-applications/${applicationId}/documents/${doc.documentId}/verification`
        )
        .set('Authorization', `Bearer ${admin}`)
        .send({ status: 'VERIFIED', notes: 'Checked against issuing authority records' })
        .expect(200);
    }
  }

  it('Scenario A: submit → verify → approve → invitation signup → audit', async () => {
    const { app, appRepo } = buildApp();
    const { applicationId } = await createSubmittedApplication(app, 'LIC-A-001');

    const admin = tokenFor(ADMIN_ID, 'SYSTEM_ADMIN');
    await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/start-review`)
      .set('Authorization', `Bearer ${admin}`)
      .send({})
      .expect(200);

    await verifyAllDocuments(app, applicationId);

    const approval = await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/approve`)
      .set('Authorization', `Bearer ${admin}`)
      .send({})
      .expect(200);
    assert.ok(approval.body.facilityId);
    assert.ok(approval.body.invitationToken);
    assert.equal(approval.body.invitedEmail, 'rep@example.et');

    const stored = await appRepo.findApplicationById(applicationId);
    assert.equal(stored?.status, 'APPROVED');
    assert.equal(stored?.facilityId, approval.body.facilityId);

    // Duplicate approval is rejected.
    await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/approve`)
      .set('Authorization', `Bearer ${admin}`)
      .send({})
      .expect(409);

    const preview = await request(app)
      .post('/api/v1/facility-applications/invitations/verify')
      .send({ token: approval.body.invitationToken })
      .expect(200);
    assert.equal(preview.body.invitedEmail, 'rep@example.et');

    const accepted = await request(app)
      .post('/api/v1/facility-applications/invitations/accept')
      .send({
        token: approval.body.invitationToken,
        fullName: 'Selam Tesfaye',
        phone: '+251911223344',
        password: 'Str0ngPass!',
      });
    // The seeded patient already owns rep@example.et, so signup must be refused.
    assert.equal(accepted.status, 409);

    const linked = await request(app)
      .post('/api/v1/facility-applications/invitations/accept')
      .set('Authorization', `Bearer ${tokenFor(OTHER_ID, 'PATIENT')}`)
      .send({ token: approval.body.invitationToken })
      .expect(200);
    assert.equal(linked.body.role, 'FACILITY_ADMIN');
    assert.ok(linked.body.accessToken);
    assert.equal(appRepo.staffByUser.get(OTHER_ID), approval.body.facilityId);

    // Reuse of the accepted token fails.
    await request(app)
      .post('/api/v1/facility-applications/invitations/verify')
      .send({ token: approval.body.invitationToken })
      .expect(409);

    const audit = await request(app)
      .get(
        `/api/v1/admin/facility-applications/audit?applicationId=${applicationId}&limit=50`
      )
      .set('Authorization', `Bearer ${admin}`)
      .expect(200);
    const actions = audit.body.items.map((a: { action: string }) => a.action);
    for (const expected of [
      'APPLICATION_CREATED',
      'APPLICATION_SUBMITTED',
      'APPLICATION_REVIEW_STARTED',
      'DOCUMENT_VERIFIED',
      'APPLICATION_APPROVED',
      'FACILITY_ACTIVATED',
      'INVITATION_CREATED',
      'INVITATION_ACCEPTED',
    ]) {
      assert.ok(actions.includes(expected), `missing audit action ${expected}`);
    }
  });

  it('blocks approval while required documents are unverified', async () => {
    const { app } = buildApp();
    const { applicationId } = await createSubmittedApplication(app, 'LIC-B-002');
    const admin = tokenFor(ADMIN_ID, 'SYSTEM_ADMIN');
    const res = await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/approve`)
      .set('Authorization', `Bearer ${admin}`)
      .send({})
      .expect(409);
    assert.equal(res.body.code, 'REQUIRED_DOCUMENTS_UNVERIFIED');
  });

  it('Scenario B/C: invalid license → request info → replace → resubmit → approve', async () => {
    const { app } = buildApp();
    const { applicationId, applicant } = await createSubmittedApplication(
      app,
      'LIC-C-003'
    );
    const admin = tokenFor(ADMIN_ID, 'SYSTEM_ADMIN');

    const docs = await request(app)
      .get(`/api/v1/admin/facility-applications/${applicationId}/documents`)
      .set('Authorization', `Bearer ${admin}`)
      .expect(200);
    const license = docs.body.items.find(
      (d: { documentType: string }) => d.documentType === 'OPERATING_LICENSE'
    );

    await request(app)
      .patch(
        `/api/v1/admin/facility-applications/${applicationId}/documents/${license.documentId}/verification`
      )
      .set('Authorization', `Bearer ${admin}`)
      .send({ status: 'INVALID', notes: 'License number does not match EFDA records' })
      .expect(200);

    await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/request-info`)
      .set('Authorization', `Bearer ${admin}`)
      .send({
        message: 'Please upload a corrected operating license.',
        documentIds: [license.documentId],
      })
      .expect(200);

    // Applicant replaces the license while corrections are open.
    await request(app)
      .post(`/api/v1/facility-applications/${applicationId}/documents`)
      .set('Authorization', `Bearer ${applicant}`)
      .send({
        documentType: 'OPERATING_LICENSE',
        fileName: 'license-corrected.pdf',
        mimeType: 'application/pdf',
        dataBase64: pdfBase64('corrected'),
      })
      .expect(201);

    await request(app)
      .post(`/api/v1/facility-applications/${applicationId}/resubmit`)
      .set('Authorization', `Bearer ${applicant}`)
      .send({})
      .expect(200);

    await verifyAllDocuments(app, applicationId);
    await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/approve`)
      .set('Authorization', `Bearer ${admin}`)
      .send({})
      .expect(200);
  });

  it('Scenario D: rejection requires a reason and keeps the facility inactive', async () => {
    const { app, appRepo } = buildApp();
    const { applicationId } = await createSubmittedApplication(app, 'LIC-D-004');
    const admin = tokenFor(ADMIN_ID, 'SYSTEM_ADMIN');

    await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/reject`)
      .set('Authorization', `Bearer ${admin}`)
      .send({ reason: 'no' })
      .expect(400);

    await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/reject`)
      .set('Authorization', `Bearer ${admin}`)
      .send({ reason: 'Operating license could not be authenticated with EFDA.' })
      .expect(200);

    const stored = await appRepo.findApplicationById(applicationId);
    assert.equal(stored?.status, 'REJECTED');
    assert.equal(stored?.facilityId, null);
  });

  it('Scenario E/F: invitation security and authorization boundaries', async () => {
    const { app, appRepo } = buildApp();
    const { applicationId } = await createSubmittedApplication(app, 'LIC-E-005');
    const admin = tokenFor(ADMIN_ID, 'SYSTEM_ADMIN');
    const applicant = tokenFor(APPLICANT_ID, 'APPLIER');

    // Another applicant cannot read the application.
    await request(app)
      .get(`/api/v1/facility-applications/${applicationId}`)
      .set('Authorization', `Bearer ${tokenFor(OTHER_ID, 'APPLIER')}`)
      .expect(404);

    // Patients cannot use the applicant application endpoints.
    await request(app)
      .post('/api/v1/facility-applications')
      .set('Authorization', `Bearer ${tokenFor(OTHER_ID, 'PATIENT')}`)
      .send(fullApplicationBody('LIC-E-006'))
      .expect(403);
    await request(app)
      .get('/api/v1/facility-applications')
      .set('Authorization', `Bearer ${tokenFor(OTHER_ID, 'PATIENT')}`)
      .expect(403);

    // Applicants cannot reach admin functions.
    await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/approve`)
      .set('Authorization', `Bearer ${applicant}`)
      .send({})
      .expect(403);

    // Duplicate live application for the same license is refused.
    await request(app)
      .post('/api/v1/facility-applications')
      .set('Authorization', `Bearer ${applicant}`)
      .send(fullApplicationBody('LIC-E-005'))
      .expect(409);

    await verifyAllDocuments(app, applicationId);
    const approval = await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/approve`)
      .set('Authorization', `Bearer ${admin}`)
      .send({})
      .expect(200);
    const oldToken = approval.body.invitationToken as string;

    // Resend revokes the previous pending invitation.
    const resent = await request(app)
      .post(`/api/v1/admin/facility-applications/${applicationId}/invitations/resend`)
      .set('Authorization', `Bearer ${admin}`)
      .send({})
      .expect(201);
    await request(app)
      .post('/api/v1/facility-applications/invitations/accept')
      .set('Authorization', `Bearer ${tokenFor(OTHER_ID, 'PATIENT')}`)
      .send({ token: oldToken })
      .expect(403);

    // Expired invitations are refused.
    const invitations = await appRepo.listInvitationsForApplication(applicationId);
    const pending = invitations.find((i) => i.status === 'PENDING');
    assert.ok(pending);
    pending.expiresAt = new Date(Date.now() - 1000);
    await request(app)
      .post('/api/v1/facility-applications/invitations/accept')
      .set('Authorization', `Bearer ${tokenFor(OTHER_ID, 'PATIENT')}`)
      .send({ token: resent.body.invitationToken })
      .expect(403);

    // Invalid token format/content is refused.
    await request(app)
      .post('/api/v1/facility-applications/invitations/verify')
      .send({ token: 'not-a-real-token-123456' })
      .expect(404);

    // Audit records are admin-only.
    await request(app)
      .get('/api/v1/admin/facility-applications/audit')
      .set('Authorization', `Bearer ${applicant}`)
      .expect(403);
  });

  it('validates document content (magic bytes) and file presence rules', async () => {
    const { app } = buildApp();
    const applicant = tokenFor(APPLICANT_ID, 'APPLIER');
    const created = await request(app)
      .post('/api/v1/facility-applications')
      .set('Authorization', `Bearer ${applicant}`)
      .send(fullApplicationBody('LIC-F-006'))
      .expect(201);
    const applicationId = created.body.applicationId as string;

    const fakePdf = Buffer.from('MZ executable pretending to be pdf').toString(
      'base64'
    );
    const res = await request(app)
      .post(`/api/v1/facility-applications/${applicationId}/documents`)
      .set('Authorization', `Bearer ${applicant}`)
      .send({
        documentType: 'OPERATING_LICENSE',
        fileName: 'license.pdf',
        mimeType: 'application/pdf',
        dataBase64: fakePdf,
      })
      .expect(400);
    assert.equal(res.body.code, 'INVALID_DOCUMENT');

    // Submission without required documents is refused.
    const submit = await request(app)
      .post(`/api/v1/facility-applications/${applicationId}/submit`)
      .set('Authorization', `Bearer ${applicant}`)
      .send({})
      .expect(400);
    assert.equal(submit.body.code, 'REQUIRED_DOCUMENTS_MISSING');
  });
});
