import { Pool } from 'pg';

export type FacilityApplicationStatus =
  | 'DRAFT'
  | 'SUBMITTED'
  | 'UNDER_REVIEW'
  | 'ADDITIONAL_INFO_REQUIRED'
  | 'APPROVED'
  | 'REJECTED';

export type FacilityDocumentType =
  | 'OPERATING_LICENSE'
  | 'REGISTRATION_CERTIFICATE'
  | 'AUTHORIZATION_LETTER'
  | 'OTHER';

export type DocumentVerificationStatus =
  | 'PENDING'
  | 'VERIFIED'
  | 'INVALID'
  | 'EXPIRED'
  | 'INFO_REQUIRED';

export type FacilityInvitationStatus = 'PENDING' | 'ACCEPTED' | 'REVOKED' | 'EXPIRED';

export interface FacilityApplicationRecord {
  applicationId: string;
  applicationReference: string;
  applicantUserId: string;
  facilityId: string | null;
  facilityName: string;
  facilityNameAmharic: string | null;
  facilityType: string;
  description: string | null;
  registrationNumber: string | null;
  licenseNumber: string | null;
  licenseIssuingAuthority: string | null;
  yearEstablished: number | null;
  officialEmail: string | null;
  officialPhone: string | null;
  alternatePhone: string | null;
  website: string | null;
  region: string;
  zone: string | null;
  city: string;
  subCity: string | null;
  streetAddress: string | null;
  latitude: number | null;
  longitude: number | null;
  services: string | null;
  specialties: string | null;
  departments: string | null;
  operatingHours: string | null;
  emergencyServices: boolean;
  appointmentAvailability: boolean;
  representativeFullName: string | null;
  representativeTitle: string | null;
  representativePhone: string | null;
  representativeEmail: string | null;
  representativeAuthorizationConfirmed: boolean;
  submissionConfirmed: boolean;
  status: FacilityApplicationStatus;
  submittedAt: Date | null;
  reviewedBy: string | null;
  reviewedAt: Date | null;
  approvedBy: string | null;
  approvedAt: Date | null;
  rejectedBy: string | null;
  rejectedAt: Date | null;
  rejectionReason: string | null;
  infoRequestMessage: string | null;
  createdAt: Date;
  updatedAt: Date;
  requiredDocumentCount?: number;
  verifiedDocumentCount?: number;
  pendingDocumentCount?: number;
}

export interface FacilityApplicationDocumentRecord {
  documentId: string;
  applicationId: string;
  documentType: FacilityDocumentType;
  fileName: string;
  mimeType: string;
  fileSize: number;
  storagePath: string;
  isRequired: boolean;
  isCurrent: boolean;
  replacedFromId: string | null;
  verificationStatus: DocumentVerificationStatus;
  verificationNotes: string | null;
  verifiedBy: string | null;
  verifiedAt: Date | null;
  uploadedBy: string;
  createdAt: Date;
  updatedAt: Date;
}

export interface FacilityInvitationRecord {
  invitationId: string;
  facilityId: string;
  applicationId: string | null;
  invitedEmail: string;
  invitedBy: string;
  status: FacilityInvitationStatus;
  expiresAt: Date;
  acceptedAt: Date | null;
  acceptedUserId: string | null;
  revokedAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
}

export interface FacilityApplicationAuditRecord {
  auditId: string;
  actorUserId: string | null;
  actorRole: string | null;
  action: string;
  entityType: string;
  entityId: string | null;
  description: string | null;
  previousStatus: string | null;
  newStatus: string | null;
  facilityId: string | null;
  applicationId: string | null;
  metadata: Record<string, unknown>;
  createdAt: Date;
}

export interface FacilityApplicationCreateInput {
  applicationReference: string;
  applicantUserId: string;
  facilityName: string;
  facilityNameAmharic?: string;
  facilityType?: string;
  description?: string;
  registrationNumber?: string;
  licenseNumber?: string;
  licenseIssuingAuthority?: string;
  yearEstablished?: number;
  officialEmail?: string;
  officialPhone?: string;
  alternatePhone?: string;
  website?: string;
  region?: string;
  zone?: string;
  city?: string;
  subCity?: string;
  streetAddress?: string;
  latitude?: number;
  longitude?: number;
  services?: string;
  specialties?: string;
  departments?: string;
  operatingHours?: string;
  emergencyServices?: boolean;
  appointmentAvailability?: boolean;
  representativeFullName?: string;
  representativeTitle?: string;
  representativePhone?: string;
  representativeEmail?: string;
  representativeAuthorizationConfirmed?: boolean;
  submissionConfirmed?: boolean;
}

export type FacilityApplicationPatch = Partial<
  Omit<FacilityApplicationCreateInput, 'applicationReference' | 'applicantUserId'>
>;

export interface FacilityApplicationAdminFilter {
  q?: string;
  status?: FacilityApplicationStatus;
  facilityType?: string;
  region?: string;
  city?: string;
  documentStatus?: DocumentVerificationStatus;
  submittedFrom?: string;
  submittedTo?: string;
  sort?: 'newest' | 'oldest' | 'status';
  page: number;
  limit: number;
}

export interface FacilityApplicationStats {
  total: number;
  newCount: number;
  submitted: number;
  underReview: number;
  infoRequired: number;
  approved: number;
  rejected: number;
  pendingDocuments: number;
}

export interface FacilityApplicationRepository {
  createApplication(
    input: FacilityApplicationCreateInput
  ): Promise<FacilityApplicationRecord>;
  findApplicationById(
    applicationId: string
  ): Promise<FacilityApplicationRecord | null>;
  findApplicationByReference(
    reference: string
  ): Promise<FacilityApplicationRecord | null>;
  updateApplication(
    applicationId: string,
    patch: FacilityApplicationPatch
  ): Promise<FacilityApplicationRecord | null>;
  updateApplicationStatus(
    applicationId: string,
    status: FacilityApplicationStatus,
    fields?: {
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
    }
  ): Promise<FacilityApplicationRecord | null>;
  listApplicationsByApplicant(
    userId: string
  ): Promise<FacilityApplicationRecord[]>;
  listApplicationsForAdmin(filter: FacilityApplicationAdminFilter): Promise<{
    items: FacilityApplicationRecord[];
    total: number;
  }>;
  getApplicationStats(): Promise<FacilityApplicationStats>;
  createDocument(input: {
    applicationId: string;
    documentType: FacilityDocumentType;
    fileName: string;
    mimeType: string;
    fileSize: number;
    storagePath: string;
    isRequired: boolean;
    replacedFromId?: string | null;
    uploadedBy: string;
  }): Promise<FacilityApplicationDocumentRecord>;
  findDocumentById(
    documentId: string
  ): Promise<FacilityApplicationDocumentRecord | null>;
  listDocuments(
    applicationId: string,
    currentOnly: boolean
  ): Promise<FacilityApplicationDocumentRecord[]>;
  markCurrentDocumentsReplaced(
    applicationId: string,
    documentType: FacilityDocumentType
  ): Promise<FacilityApplicationDocumentRecord | null>;
  updateDocumentVerification(
    documentId: string,
    status: DocumentVerificationStatus,
    notes: string | null,
    verifiedBy: string
  ): Promise<FacilityApplicationDocumentRecord | null>;
  findLiveApplicationByLicenseNumber(
    licenseNumber: string,
    excludeApplicationId?: string
  ): Promise<FacilityApplicationRecord | null>;
  findLiveApplicationByRegistrationNumber(
    registrationNumber: string,
    excludeApplicationId?: string
  ): Promise<FacilityApplicationRecord | null>;
  findFacilityIdByLicenseNumber(
    licenseNumber: string
  ): Promise<string | null>;
  approveApplication(input: {
    applicationId: string;
    adminUserId: string;
    invitation: { invitedEmail: string; tokenHash: string; expiresAt: Date };
  }): Promise<{ facilityId: string; invitationId: string }>;
  createInvitation(input: {
    facilityId: string;
    applicationId?: string | null;
    invitedEmail: string;
    invitedBy: string;
    tokenHash: string;
    expiresAt: Date;
  }): Promise<FacilityInvitationRecord>;
  findInvitationByTokenHash(
    tokenHash: string
  ): Promise<FacilityInvitationRecord | null>;
  findInvitationById(
    invitationId: string
  ): Promise<FacilityInvitationRecord | null>;
  listInvitationsForApplication(
    applicationId: string
  ): Promise<FacilityInvitationRecord[]>;
  revokePendingInvitations(facilityId: string, invitedEmail: string): Promise<void>;
  revokeInvitation(invitationId: string): Promise<boolean>;
  expireInvitation(invitationId: string): Promise<boolean>;
  acceptInvitationNewUser(input: {
    invitationId: string;
    fullName: string;
    title?: string | null;
    phoneE164: string;
    passwordHash: string;
  }): Promise<{ userId: string }>;
  acceptInvitationLinkUser(input: {
    invitationId: string;
    userId: string;
  }): Promise<{ userId: string }>;
  insertAudit(input: {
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
  }): Promise<void>;
  listAudit(filter: {
    applicationId?: string;
    facilityId?: string;
    limit: number;
  }): Promise<FacilityApplicationAuditRecord[]>;
  listSystemAdminUserIds(): Promise<string[]>;
}

const APPLICATION_COLUMNS = `
  application_id, application_reference, applicant_user_id, facility_id,
  facility_name, facility_name_amharic, facility_type, description,
  registration_number, license_number, license_issuing_authority,
  year_established, official_email, official_phone, alternate_phone, website,
  region, zone, city, sub_city, street_address, latitude, longitude,
  services, specialties, departments, operating_hours, emergency_services,
  appointment_availability, representative_full_name, representative_title,
  representative_phone, representative_email,
  representative_authorization_confirmed, submission_confirmed, status,
  submitted_at, reviewed_by, reviewed_at, approved_by, approved_at,
  rejected_by, rejected_at, rejection_reason, info_request_message,
  created_at, updated_at
`;

const PATCH_COLUMNS: Record<keyof FacilityApplicationPatch, string> = {
  facilityName: 'facility_name',
  facilityNameAmharic: 'facility_name_amharic',
  facilityType: 'facility_type',
  description: 'description',
  registrationNumber: 'registration_number',
  licenseNumber: 'license_number',
  licenseIssuingAuthority: 'license_issuing_authority',
  yearEstablished: 'year_established',
  officialEmail: 'official_email',
  officialPhone: 'official_phone',
  alternatePhone: 'alternate_phone',
  website: 'website',
  region: 'region',
  zone: 'zone',
  city: 'city',
  subCity: 'sub_city',
  streetAddress: 'street_address',
  latitude: 'latitude',
  longitude: 'longitude',
  services: 'services',
  specialties: 'specialties',
  departments: 'departments',
  operatingHours: 'operating_hours',
  emergencyServices: 'emergency_services',
  appointmentAvailability: 'appointment_availability',
  representativeFullName: 'representative_full_name',
  representativeTitle: 'representative_title',
  representativePhone: 'representative_phone',
  representativeEmail: 'representative_email',
  representativeAuthorizationConfirmed: 'representative_authorization_confirmed',
  submissionConfirmed: 'submission_confirmed',
};

function strOrNull(v: unknown): string | null {
  return v === null || v === undefined ? null : String(v);
}

function dateOrNull(v: unknown): Date | null {
  return v === null || v === undefined ? null : new Date(String(v));
}

export class PostgresFacilityApplicationRepository
  implements FacilityApplicationRepository
{
  constructor(private readonly pool: Pool) {}

  private mapApplication(
    row: Record<string, unknown>
  ): FacilityApplicationRecord {
    return {
      applicationId: String(row.application_id),
      applicationReference: String(row.application_reference),
      applicantUserId: String(row.applicant_user_id),
      facilityId: strOrNull(row.facility_id),
      facilityName: String(row.facility_name),
      facilityNameAmharic: strOrNull(row.facility_name_amharic),
      facilityType: String(row.facility_type),
      description: strOrNull(row.description),
      registrationNumber: strOrNull(row.registration_number),
      licenseNumber: strOrNull(row.license_number),
      licenseIssuingAuthority: strOrNull(row.license_issuing_authority),
      yearEstablished:
        row.year_established === null || row.year_established === undefined
          ? null
          : Number(row.year_established),
      officialEmail: strOrNull(row.official_email),
      officialPhone: strOrNull(row.official_phone),
      alternatePhone: strOrNull(row.alternate_phone),
      website: strOrNull(row.website),
      region: String(row.region),
      zone: strOrNull(row.zone),
      city: String(row.city),
      subCity: strOrNull(row.sub_city),
      streetAddress: strOrNull(row.street_address),
      latitude: row.latitude === null ? null : Number(row.latitude),
      longitude: row.longitude === null ? null : Number(row.longitude),
      services: strOrNull(row.services),
      specialties: strOrNull(row.specialties),
      departments: strOrNull(row.departments),
      operatingHours: strOrNull(row.operating_hours),
      emergencyServices: Boolean(row.emergency_services),
      appointmentAvailability: Boolean(row.appointment_availability),
      representativeFullName: strOrNull(row.representative_full_name),
      representativeTitle: strOrNull(row.representative_title),
      representativePhone: strOrNull(row.representative_phone),
      representativeEmail: strOrNull(row.representative_email),
      representativeAuthorizationConfirmed: Boolean(
        row.representative_authorization_confirmed
      ),
      submissionConfirmed: Boolean(row.submission_confirmed),
      status: row.status as FacilityApplicationStatus,
      submittedAt: dateOrNull(row.submitted_at),
      reviewedBy: strOrNull(row.reviewed_by),
      reviewedAt: dateOrNull(row.reviewed_at),
      approvedBy: strOrNull(row.approved_by),
      approvedAt: dateOrNull(row.approved_at),
      rejectedBy: strOrNull(row.rejected_by),
      rejectedAt: dateOrNull(row.rejected_at),
      rejectionReason: strOrNull(row.rejection_reason),
      infoRequestMessage: strOrNull(row.info_request_message),
      createdAt: new Date(String(row.created_at)),
      updatedAt: new Date(String(row.updated_at)),
      requiredDocumentCount:
        row.required_document_count === undefined
          ? undefined
          : Number(row.required_document_count),
      verifiedDocumentCount:
        row.verified_document_count === undefined
          ? undefined
          : Number(row.verified_document_count),
      pendingDocumentCount:
        row.pending_document_count === undefined
          ? undefined
          : Number(row.pending_document_count),
    };
  }

  private mapDocument(
    row: Record<string, unknown>
  ): FacilityApplicationDocumentRecord {
    return {
      documentId: String(row.document_id),
      applicationId: String(row.application_id),
      documentType: row.document_type as FacilityDocumentType,
      fileName: String(row.file_name),
      mimeType: String(row.mime_type),
      fileSize: Number(row.file_size),
      storagePath: String(row.storage_path),
      isRequired: Boolean(row.is_required),
      isCurrent: Boolean(row.is_current),
      replacedFromId: strOrNull(row.replaced_from_id),
      verificationStatus: row.verification_status as DocumentVerificationStatus,
      verificationNotes: strOrNull(row.verification_notes),
      verifiedBy: strOrNull(row.verified_by),
      verifiedAt: dateOrNull(row.verified_at),
      uploadedBy: String(row.uploaded_by),
      createdAt: new Date(String(row.created_at)),
      updatedAt: new Date(String(row.updated_at)),
    };
  }

  private mapInvitation(
    row: Record<string, unknown>
  ): FacilityInvitationRecord {
    return {
      invitationId: String(row.invitation_id),
      facilityId: String(row.facility_id),
      applicationId: strOrNull(row.application_id),
      invitedEmail: String(row.invited_email),
      invitedBy: String(row.invited_by),
      status: row.status as FacilityInvitationStatus,
      expiresAt: new Date(String(row.expires_at)),
      acceptedAt: dateOrNull(row.accepted_at),
      acceptedUserId: strOrNull(row.accepted_user_id),
      revokedAt: dateOrNull(row.revoked_at),
      createdAt: new Date(String(row.created_at)),
      updatedAt: new Date(String(row.updated_at)),
    };
  }

  async createApplication(input: FacilityApplicationCreateInput) {
    const res = await this.pool.query(
      `INSERT INTO facility_applications (
         application_reference, applicant_user_id, facility_name,
         facility_name_amharic, facility_type, description, registration_number,
         license_number, license_issuing_authority, year_established,
         official_email, official_phone, alternate_phone, website, region, zone,
         city, sub_city, street_address, latitude, longitude, services,
         specialties, departments, operating_hours, emergency_services,
         appointment_availability, representative_full_name,
         representative_title, representative_phone, representative_email,
         representative_authorization_confirmed, submission_confirmed
       ) VALUES (
         $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16,
         $17, $18, $19, $20, $21, $22, $23, $24, $25, $26, $27, $28, $29, $30,
         $31, $32, $33
       )
       RETURNING ${APPLICATION_COLUMNS}`,
      [
        input.applicationReference,
        input.applicantUserId,
        input.facilityName,
        input.facilityNameAmharic ?? null,
        input.facilityType ?? 'Hospital',
        input.description ?? null,
        input.registrationNumber ?? null,
        input.licenseNumber ?? null,
        input.licenseIssuingAuthority ?? null,
        input.yearEstablished ?? null,
        input.officialEmail ?? null,
        input.officialPhone ?? null,
        input.alternatePhone ?? null,
        input.website ?? null,
        input.region ?? 'Addis Ababa',
        input.zone ?? null,
        input.city ?? 'Addis Ababa',
        input.subCity ?? null,
        input.streetAddress ?? null,
        input.latitude ?? null,
        input.longitude ?? null,
        input.services ?? null,
        input.specialties ?? null,
        input.departments ?? null,
        input.operatingHours ?? null,
        input.emergencyServices ?? false,
        input.appointmentAvailability ?? true,
        input.representativeFullName ?? null,
        input.representativeTitle ?? null,
        input.representativePhone ?? null,
        input.representativeEmail ?? null,
        input.representativeAuthorizationConfirmed ?? false,
        input.submissionConfirmed ?? false,
      ]
    );
    return this.mapApplication(res.rows[0]);
  }

  async findApplicationById(applicationId: string) {
    const res = await this.pool.query(
      `SELECT ${APPLICATION_COLUMNS} FROM facility_applications
       WHERE application_id = $1 LIMIT 1`,
      [applicationId]
    );
    return res.rowCount ? this.mapApplication(res.rows[0]) : null;
  }

  async findApplicationByReference(reference: string) {
    const res = await this.pool.query(
      `SELECT ${APPLICATION_COLUMNS} FROM facility_applications
       WHERE application_reference = $1 LIMIT 1`,
      [reference]
    );
    return res.rowCount ? this.mapApplication(res.rows[0]) : null;
  }

  async updateApplication(
    applicationId: string,
    patch: FacilityApplicationPatch
  ) {
    const sets: string[] = [];
    const params: unknown[] = [];
    for (const [key, column] of Object.entries(PATCH_COLUMNS) as [
      keyof FacilityApplicationPatch,
      string,
    ][]) {
      const value = patch[key];
      if (value !== undefined) {
        params.push(value);
        sets.push(`${column} = $${params.length}`);
      }
    }
    if (sets.length === 0) return this.findApplicationById(applicationId);
    params.push(applicationId);
    const res = await this.pool.query(
      `UPDATE facility_applications
       SET ${sets.join(', ')}, updated_at = NOW()
       WHERE application_id = $${params.length}
       RETURNING ${APPLICATION_COLUMNS}`,
      params
    );
    return res.rowCount ? this.mapApplication(res.rows[0]) : null;
  }

  async updateApplicationStatus(
    applicationId: string,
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
    const res = await this.pool.query(
      `UPDATE facility_applications
       SET status = $2,
           submitted_at = COALESCE($3, submitted_at),
           reviewed_by = COALESCE($4, reviewed_by),
           reviewed_at = COALESCE($5, reviewed_at),
           approved_by = COALESCE($6, approved_by),
           approved_at = COALESCE($7, approved_at),
           rejected_by = COALESCE($8, rejected_by),
           rejected_at = COALESCE($9, rejected_at),
           rejection_reason = CASE WHEN $10::boolean THEN $11 ELSE rejection_reason END,
           info_request_message = CASE WHEN $12::boolean THEN $13 ELSE info_request_message END,
           facility_id = COALESCE($14, facility_id),
           updated_at = NOW()
       WHERE application_id = $1
       RETURNING ${APPLICATION_COLUMNS}`,
      [
        applicationId,
        status,
        fields.submittedAt ?? null,
        fields.reviewedBy ?? null,
        fields.reviewedAt ?? null,
        fields.approvedBy ?? null,
        fields.approvedAt ?? null,
        fields.rejectedBy ?? null,
        fields.rejectedAt ?? null,
        fields.rejectionReason !== undefined,
        fields.rejectionReason ?? null,
        fields.infoRequestMessage !== undefined,
        fields.infoRequestMessage ?? null,
        fields.facilityId ?? null,
      ]
    );
    return res.rowCount ? this.mapApplication(res.rows[0]) : null;
  }

  async listApplicationsByApplicant(userId: string) {
    const res = await this.pool.query(
      `SELECT ${APPLICATION_COLUMNS} FROM facility_applications
       WHERE applicant_user_id = $1
       ORDER BY created_at DESC`,
      [userId]
    );
    return res.rows.map((r) => this.mapApplication(r));
  }

  async listApplicationsForAdmin(filter: FacilityApplicationAdminFilter) {
    const conditions: string[] = [];
    const params: unknown[] = [];

    if (filter.q) {
      params.push(`%${filter.q}%`);
      const idx = params.length;
      conditions.push(
        `(a.facility_name ILIKE $${idx} OR a.application_reference ILIKE $${idx}
          OR COALESCE(a.license_number, '') ILIKE $${idx}
          OR COALESCE(a.region, '') ILIKE $${idx} OR COALESCE(a.city, '') ILIKE $${idx}
          OR COALESCE(a.representative_full_name, '') ILIKE $${idx})`
      );
    }
    if (filter.status) {
      params.push(filter.status);
      conditions.push(`a.status = $${params.length}`);
    }
    if (filter.facilityType) {
      params.push(filter.facilityType);
      conditions.push(`a.facility_type = $${params.length}`);
    }
    if (filter.region) {
      params.push(filter.region);
      conditions.push(`a.region ILIKE $${params.length}`);
    }
    if (filter.city) {
      params.push(filter.city);
      conditions.push(`a.city ILIKE $${params.length}`);
    }
    if (filter.submittedFrom) {
      params.push(filter.submittedFrom);
      conditions.push(`a.submitted_at >= $${params.length}`);
    }
    if (filter.submittedTo) {
      params.push(filter.submittedTo);
      conditions.push(`a.submitted_at < $${params.length}`);
    }
    if (filter.documentStatus) {
      params.push(filter.documentStatus);
      conditions.push(
        `EXISTS (SELECT 1 FROM facility_application_documents d
          WHERE d.application_id = a.application_id AND d.is_current = TRUE
            AND d.verification_status = $${params.length})`
      );
    }

    const whereClause = conditions.length
      ? `WHERE ${conditions.join(' AND ')}`
      : '';
    const orderBy =
      filter.sort === 'oldest'
        ? 'a.created_at ASC'
        : filter.sort === 'status'
          ? 'a.status ASC, a.created_at DESC'
          : 'a.created_at DESC';

    const countRes = await this.pool.query<{ count: string }>(
      `SELECT COUNT(*)::text AS count FROM facility_applications a ${whereClause}`,
      params
    );
    const total = Number(countRes.rows[0]?.count ?? 0);

    params.push(filter.limit, (filter.page - 1) * filter.limit);
    const res = await this.pool.query(
      `SELECT a.*, 
         (SELECT COUNT(*)::int FROM facility_application_documents d
          WHERE d.application_id = a.application_id AND d.is_current = TRUE AND d.is_required) AS required_document_count,
         (SELECT COUNT(*)::int FROM facility_application_documents d
          WHERE d.application_id = a.application_id AND d.is_current = TRUE AND d.is_required AND d.verification_status = 'VERIFIED') AS verified_document_count,
         (SELECT COUNT(*)::int FROM facility_application_documents d
          WHERE d.application_id = a.application_id AND d.is_current = TRUE AND d.verification_status = 'PENDING') AS pending_document_count
       FROM facility_applications a ${whereClause}
       ORDER BY ${orderBy}
       LIMIT $${params.length - 1} OFFSET $${params.length}`,
      params
    );
    return { items: res.rows.map((r) => this.mapApplication(r)), total };
  }

  async getApplicationStats(): Promise<FacilityApplicationStats> {
    const res = await this.pool.query(
      `SELECT
         COUNT(*)::int AS total,
         COUNT(*) FILTER (WHERE status = 'SUBMITTED' AND submitted_at >= NOW() - INTERVAL '7 days')::int AS new_count,
         COUNT(*) FILTER (WHERE status = 'SUBMITTED')::int AS submitted,
         COUNT(*) FILTER (WHERE status = 'UNDER_REVIEW')::int AS under_review,
         COUNT(*) FILTER (WHERE status = 'ADDITIONAL_INFO_REQUIRED')::int AS info_required,
         COUNT(*) FILTER (WHERE status = 'APPROVED')::int AS approved,
         COUNT(*) FILTER (WHERE status = 'REJECTED')::int AS rejected
       FROM facility_applications`
    );
    const docs = await this.pool.query<{ count: number }>(
      `SELECT COUNT(*)::int AS count FROM facility_application_documents
       WHERE is_current = TRUE AND verification_status = 'PENDING'`
    );
    const row = res.rows[0];
    return {
      total: Number(row.total),
      newCount: Number(row.new_count),
      submitted: Number(row.submitted),
      underReview: Number(row.under_review),
      infoRequired: Number(row.info_required),
      approved: Number(row.approved),
      rejected: Number(row.rejected),
      pendingDocuments: Number(docs.rows[0]?.count ?? 0),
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
    const res = await this.pool.query(
      `INSERT INTO facility_application_documents (
         application_id, document_type, file_name, mime_type, file_size,
         storage_path, is_required, replaced_from_id, uploaded_by
       ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
       RETURNING *`,
      [
        input.applicationId,
        input.documentType,
        input.fileName,
        input.mimeType,
        input.fileSize,
        input.storagePath,
        input.isRequired,
        input.replacedFromId ?? null,
        input.uploadedBy,
      ]
    );
    return this.mapDocument(res.rows[0]);
  }

  async findDocumentById(documentId: string) {
    const res = await this.pool.query(
      `SELECT * FROM facility_application_documents WHERE document_id = $1 LIMIT 1`,
      [documentId]
    );
    return res.rowCount ? this.mapDocument(res.rows[0]) : null;
  }

  async listDocuments(applicationId: string, currentOnly: boolean) {
    const res = await this.pool.query(
      `SELECT * FROM facility_application_documents
       WHERE application_id = $1 ${currentOnly ? 'AND is_current = TRUE' : ''}
       ORDER BY created_at DESC`,
      [applicationId]
    );
    return res.rows.map((r) => this.mapDocument(r));
  }

  async markCurrentDocumentsReplaced(
    applicationId: string,
    documentType: FacilityDocumentType
  ) {
    const res = await this.pool.query(
      `UPDATE facility_application_documents
       SET is_current = FALSE, updated_at = NOW()
       WHERE application_id = $1 AND document_type = $2 AND is_current = TRUE
       RETURNING *`,
      [applicationId, documentType]
    );
    return res.rowCount ? this.mapDocument(res.rows[0]) : null;
  }

  async updateDocumentVerification(
    documentId: string,
    status: DocumentVerificationStatus,
    notes: string | null,
    verifiedBy: string
  ) {
    const res = await this.pool.query(
      `UPDATE facility_application_documents
       SET verification_status = $2,
           verification_notes = $3,
           verified_by = $4,
           verified_at = NOW(),
           updated_at = NOW()
       WHERE document_id = $1
       RETURNING *`,
      [documentId, status, notes, verifiedBy]
    );
    return res.rowCount ? this.mapDocument(res.rows[0]) : null;
  }

  async findLiveApplicationByLicenseNumber(
    licenseNumber: string,
    excludeApplicationId?: string
  ) {
    const res = await this.pool.query(
      `SELECT ${APPLICATION_COLUMNS} FROM facility_applications
       WHERE LOWER(TRIM(license_number)) = LOWER(TRIM($1))
         AND status <> 'REJECTED'
         AND ($2::uuid IS NULL OR application_id <> $2)
       LIMIT 1`,
      [licenseNumber, excludeApplicationId ?? null]
    );
    return res.rowCount ? this.mapApplication(res.rows[0]) : null;
  }

  async findLiveApplicationByRegistrationNumber(
    registrationNumber: string,
    excludeApplicationId?: string
  ) {
    const res = await this.pool.query(
      `SELECT ${APPLICATION_COLUMNS} FROM facility_applications
       WHERE LOWER(TRIM(registration_number)) = LOWER(TRIM($1))
         AND status <> 'REJECTED'
         AND ($2::uuid IS NULL OR application_id <> $2)
       LIMIT 1`,
      [registrationNumber, excludeApplicationId ?? null]
    );
    return res.rowCount ? this.mapApplication(res.rows[0]) : null;
  }

  async findFacilityIdByLicenseNumber(licenseNumber: string) {
    const res = await this.pool.query<{ facility_id: string }>(
      `SELECT facility_id FROM healthcare_facilities
       WHERE LOWER(TRIM(efda_license_number)) = LOWER(TRIM($1))
         AND deleted_at IS NULL
       LIMIT 1`,
      [licenseNumber]
    );
    return res.rowCount ? res.rows[0].facility_id : null;
  }

  async approveApplication(input: {
    applicationId: string;
    adminUserId: string;
    invitation: { invitedEmail: string; tokenHash: string; expiresAt: Date };
  }) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const appRes = await client.query(
        `SELECT * FROM facility_applications WHERE application_id = $1 FOR UPDATE`,
        [input.applicationId]
      );
      if (!appRes.rowCount) {
        throw new Error('APPLICATION_NOT_FOUND');
      }
      const app = this.mapApplication(appRes.rows[0]);

      const facRes = await client.query(
        `INSERT INTO healthcare_facilities (
           verified_by, name, name_am, efda_license_number, facility_type,
           region, city, sub_city, address, latitude, longitude, phone,
           operating_hours, about, email, services, approval_policy,
           verification_status, is_active, registration_application_id
         ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, 'MANUAL', 'VERIFIED', TRUE, $17)
         RETURNING facility_id`,
        [
          input.adminUserId,
          app.facilityName,
          app.facilityNameAmharic,
          app.licenseNumber,
          app.facilityType,
          app.region,
          app.city,
          app.subCity,
          app.streetAddress ?? app.city,
          app.latitude,
          app.longitude,
          app.officialPhone,
          app.operatingHours,
          app.description,
          app.officialEmail,
          app.services,
          app.applicationId,
        ]
      );
      const facilityId = String(facRes.rows[0].facility_id);

      const departmentNames = (app.departments ?? '')
        .split(',')
        .map((d) => d.trim())
        .filter((d) => d.length > 0);
      for (const name of departmentNames.slice(0, 30)) {
        await client.query(
          `INSERT INTO departments (facility_id, name) VALUES ($1, $2)
           ON CONFLICT (facility_id, name) DO NOTHING`,
          [facilityId, name]
        );
      }

      await client.query(
        `UPDATE facility_applications
         SET status = 'APPROVED', facility_id = $2, approved_by = $3,
             approved_at = NOW(), reviewed_by = COALESCE(reviewed_by, $3),
             reviewed_at = COALESCE(reviewed_at, NOW()), updated_at = NOW()
         WHERE application_id = $1`,
        [input.applicationId, facilityId, input.adminUserId]
      );

      const invRes = await client.query(
        `INSERT INTO facility_admin_invitations (
           facility_id, application_id, invited_email, invited_by, token_hash, expires_at
         ) VALUES ($1, $2, $3, $4, $5, $6)
         RETURNING invitation_id`,
        [
          facilityId,
          input.applicationId,
          input.invitation.invitedEmail.toLowerCase(),
          input.adminUserId,
          input.invitation.tokenHash,
          input.invitation.expiresAt,
        ]
      );

      const audit = async (
        action: string,
        entityType: string,
        entityId: string | null,
        description: string,
        metadata: Record<string, unknown>
      ) => {
        await client.query(
          `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
           VALUES ($1, $2, $3, $4, $5)`,
          [
            input.adminUserId,
            action,
            entityType,
            entityId,
            JSON.stringify(metadata),
          ]
        );
      };
      await audit(
        'APPLICATION_APPROVED',
        'facility_application',
        input.applicationId,
        `Facility application ${app.applicationReference} approved`,
        {
          description: `Facility application ${app.applicationReference} approved`,
          previousStatus: app.status,
          newStatus: 'APPROVED',
          facilityId,
          applicationId: input.applicationId,
          actorRole: 'SYSTEM_ADMIN',
        }
      );
      await audit('FACILITY_ACTIVATED', 'facility', facilityId, 'Facility activated after approval', {
        description: 'Facility activated after approval',
        facilityId,
        applicationId: input.applicationId,
        actorRole: 'SYSTEM_ADMIN',
      });
      await audit(
        'INVITATION_CREATED',
        'facility_invitation',
        String(invRes.rows[0].invitation_id),
        'Facility administrator invitation created',
        {
          description: 'Facility administrator invitation created',
          facilityId,
          applicationId: input.applicationId,
          actorRole: 'SYSTEM_ADMIN',
          invitedEmail: input.invitation.invitedEmail.toLowerCase(),
        }
      );

      await client.query('COMMIT');
      return {
        facilityId,
        invitationId: String(invRes.rows[0].invitation_id),
      };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async createInvitation(input: {
    facilityId: string;
    applicationId?: string | null;
    invitedEmail: string;
    invitedBy: string;
    tokenHash: string;
    expiresAt: Date;
  }) {
    const res = await this.pool.query(
      `INSERT INTO facility_admin_invitations (
         facility_id, application_id, invited_email, invited_by, token_hash, expires_at
       ) VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING *`,
      [
        input.facilityId,
        input.applicationId ?? null,
        input.invitedEmail.toLowerCase(),
        input.invitedBy,
        input.tokenHash,
        input.expiresAt,
      ]
    );
    return this.mapInvitation(res.rows[0]);
  }

  async findInvitationByTokenHash(tokenHash: string) {
    const res = await this.pool.query(
      `SELECT * FROM facility_admin_invitations WHERE token_hash = $1 LIMIT 1`,
      [tokenHash]
    );
    return res.rowCount ? this.mapInvitation(res.rows[0]) : null;
  }

  async findInvitationById(invitationId: string) {
    const res = await this.pool.query(
      `SELECT * FROM facility_admin_invitations WHERE invitation_id = $1 LIMIT 1`,
      [invitationId]
    );
    return res.rowCount ? this.mapInvitation(res.rows[0]) : null;
  }

  async listInvitationsForApplication(applicationId: string) {
    const res = await this.pool.query(
      `SELECT * FROM facility_admin_invitations
       WHERE application_id = $1
       ORDER BY created_at DESC`,
      [applicationId]
    );
    return res.rows.map((r) => this.mapInvitation(r));
  }

  async revokePendingInvitations(facilityId: string, invitedEmail: string) {
    await this.pool.query(
      `UPDATE facility_admin_invitations
       SET status = 'REVOKED', revoked_at = NOW(), updated_at = NOW()
       WHERE facility_id = $1 AND LOWER(invited_email) = LOWER($2) AND status = 'PENDING'`,
      [facilityId, invitedEmail]
    );
  }

  async revokeInvitation(invitationId: string) {
    const res = await this.pool.query(
      `UPDATE facility_admin_invitations
       SET status = 'REVOKED', revoked_at = NOW(), updated_at = NOW()
       WHERE invitation_id = $1 AND status = 'PENDING'`,
      [invitationId]
    );
    return (res.rowCount ?? 0) > 0;
  }

  async expireInvitation(invitationId: string) {
    const res = await this.pool.query(
      `UPDATE facility_admin_invitations
       SET status = 'EXPIRED', updated_at = NOW()
       WHERE invitation_id = $1 AND status = 'PENDING'`,
      [invitationId]
    );
    return (res.rowCount ?? 0) > 0;
  }

  async acceptInvitationNewUser(input: {
    invitationId: string;
    fullName: string;
    title?: string | null;
    phoneE164: string;
    passwordHash: string;
  }) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const invRes = await client.query(
        `SELECT * FROM facility_admin_invitations WHERE invitation_id = $1 FOR UPDATE`,
        [input.invitationId]
      );
      if (!invRes.rowCount) throw new Error('INVITATION_NOT_FOUND');
      const invitation = this.mapInvitation(invRes.rows[0]);

      const userRes = await client.query<{ user_id: string }>(
        `INSERT INTO users (phone_e164, email, password_hash, role, is_email_verified, is_phone_verified)
         VALUES ($1, $2, $3, 'FACILITY_ADMIN', TRUE, TRUE)
         RETURNING user_id`,
        [
          input.phoneE164,
          invitation.invitedEmail.toLowerCase(),
          input.passwordHash,
        ]
      );
      const userId = userRes.rows[0].user_id;

      await client.query(
        `INSERT INTO facility_staff (user_id, facility_id, full_name, title, role)
         VALUES ($1, $2, $3, $4, 'FACILITY_ADMIN')`,
        [userId, invitation.facilityId, input.fullName, input.title ?? null]
      );

      await client.query(
        `UPDATE facility_admin_invitations
         SET status = 'ACCEPTED', accepted_at = NOW(), accepted_user_id = $2, updated_at = NOW()
         WHERE invitation_id = $1`,
        [input.invitationId, userId]
      );

      await client.query(
        `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
         VALUES ($1, 'INVITATION_ACCEPTED', 'facility_invitation', $2, $3)`,
        [
          userId,
          input.invitationId,
          JSON.stringify({
            description: 'Facility administrator invitation accepted (new account)',
            facilityId: invitation.facilityId,
            applicationId: invitation.applicationId,
            actorRole: 'FACILITY_ADMIN',
          }),
        ]
      );

      await client.query('COMMIT');
      return { userId };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async acceptInvitationLinkUser(input: {
    invitationId: string;
    userId: string;
  }) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const invRes = await client.query(
        `SELECT * FROM facility_admin_invitations WHERE invitation_id = $1 FOR UPDATE`,
        [input.invitationId]
      );
      if (!invRes.rowCount) throw new Error('INVITATION_NOT_FOUND');
      const invitation = this.mapInvitation(invRes.rows[0]);

      const staffRes = await client.query(
        `INSERT INTO facility_staff (user_id, facility_id, full_name, title, role)
         SELECT $1, $2, COALESCE(NULLIF((SELECT full_name FROM patients WHERE user_id = $1), ''), u.email), $3, 'FACILITY_ADMIN'
         FROM users u WHERE u.user_id = $1
         RETURNING staff_id`,
        [input.userId, invitation.facilityId, null]
      );
      if (!staffRes.rowCount) throw new Error('USER_NOT_FOUND');

      await client.query(
        `UPDATE users SET role = 'FACILITY_ADMIN', is_email_verified = TRUE, updated_at = NOW()
         WHERE user_id = $1`,
        [input.userId]
      );

      await client.query(
        `UPDATE facility_admin_invitations
         SET status = 'ACCEPTED', accepted_at = NOW(), accepted_user_id = $2, updated_at = NOW()
         WHERE invitation_id = $1`,
        [input.invitationId, input.userId]
      );

      await client.query(
        `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
         VALUES ($1, 'INVITATION_ACCEPTED', 'facility_invitation', $2, $3)`,
        [
          input.userId,
          input.invitationId,
          JSON.stringify({
            description: 'Facility administrator invitation accepted (existing account linked)',
            facilityId: invitation.facilityId,
            applicationId: invitation.applicationId,
            actorRole: 'FACILITY_ADMIN',
          }),
        ]
      );

      await client.query('COMMIT');
      return { userId: input.userId };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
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
    await this.pool.query(
      `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
       VALUES ($1, $2, $3, $4, $5)`,
      [
        input.actorUserId ?? null,
        input.action,
        input.entityType,
        input.entityId ?? null,
        JSON.stringify({
          description: input.description ?? null,
          previousStatus: input.previousStatus ?? null,
          newStatus: input.newStatus ?? null,
          facilityId: input.facilityId ?? null,
          applicationId: input.applicationId ?? null,
          actorRole: input.actorRole ?? null,
          ...(input.metadata ?? {}),
        }),
      ]
    );
  }

  async listAudit(filter: {
    applicationId?: string;
    facilityId?: string;
    limit: number;
  }) {
    const conditions: string[] = [];
    const params: unknown[] = [];
    if (filter.applicationId) {
      params.push(filter.applicationId);
      conditions.push(
        `(al.entity_id = $${params.length} OR al.metadata->>'applicationId' = $${params.length})`
      );
    }
    if (filter.facilityId) {
      params.push(filter.facilityId);
      conditions.push(
        `(al.entity_id = $${params.length} OR al.metadata->>'facilityId' = $${params.length})`
      );
    }
    const whereClause = conditions.length
      ? `WHERE ${conditions.join(' AND ')}`
      : '';
    params.push(filter.limit);
    const res = await this.pool.query(
      `SELECT al.log_id, al.actor_user_id, al.action, al.entity_type, al.entity_id,
              al.metadata, al.created_at
       FROM audit_logs al ${whereClause}
       ORDER BY al.created_at DESC
       LIMIT $${params.length}`,
      params
    );
    return res.rows.map((r) => {
      const metadata =
        typeof r.metadata === 'string' ? JSON.parse(r.metadata) : r.metadata ?? {};
      return {
        auditId: String(r.log_id),
        actorUserId: strOrNull(r.actor_user_id),
        actorRole: strOrNull(metadata.actorRole),
        action: String(r.action),
        entityType: String(r.entity_type),
        entityId: strOrNull(r.entity_id),
        description: strOrNull(metadata.description),
        previousStatus: strOrNull(metadata.previousStatus),
        newStatus: strOrNull(metadata.newStatus),
        facilityId: strOrNull(metadata.facilityId),
        applicationId: strOrNull(metadata.applicationId),
        metadata,
        createdAt: new Date(String(r.created_at)),
      };
    });
  }

  async listSystemAdminUserIds() {
    const res = await this.pool.query<{ user_id: string }>(
      `SELECT user_id FROM users WHERE role = 'SYSTEM_ADMIN' AND is_active = TRUE`
    );
    return res.rows.map((r) => r.user_id);
  }
}
