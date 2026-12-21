import { hashPassword } from '../utils/crypto';
import { normalizeEthiopianPhone } from '../utils/phone';
import {
  ApprovalPolicy,
  FacilityFilter,
  FacilityRepository,
  VerificationStatus,
} from '../repositories/facility.repository';
import { AppError } from './auth.service';

export class FacilityService {
  constructor(private readonly repo: FacilityRepository) {}

  async listVerified(filter: FacilityFilter) {
    return this.repo.listVerifiedFacilities(filter);
  }

  async getById(facilityId: string) {
    const facility = await this.repo.findFacilityById(facilityId);
    if (!facility) {
      throw new AppError(404, 'Healthcare facility not found', 'FACILITY_NOT_FOUND');
    }
    const departments = await this.repo.listDepartmentsByFacility(facilityId);
    return { ...facility, departments };
  }

  async submitFacility(input: {
    name: string;
    facilityType: string;
    region: string;
    city: string;
    subCity?: string;
    address: string;
    latitude?: number;
    longitude?: number;
    phone?: string;
    operatingHours?: string;
    approvalPolicy?: ApprovalPolicy;
    cancelWindowHours?: number;
    missedGraceMinutes?: number | null;
    noShowCooldownThreshold?: number | null;
    noShowCooldownWindowHours?: number | null;
    depositRequired?: boolean;
  }) {
    return this.repo.createFacility(input);
  }

  async verifyFacility(
    facilityId: string,
    status: VerificationStatus,
    adminUserId: string
  ) {
    const updated = await this.repo.updateVerificationStatus(
      facilityId,
      status,
      adminUserId
    );
    if (!updated) {
      throw new AppError(404, 'Healthcare facility not found', 'FACILITY_NOT_FOUND');
    }
    return updated;
  }

  async addDepartment(
    facilityId: string,
    name: string,
    description?: string,
    actor?: { userId: string; role: string }
  ) {
    if (actor?.role === 'FACILITY_ADMIN' && this.repo.findStaffFacilityId) {
      const ownFacilityId = await this.repo.findStaffFacilityId(actor.userId);
      if (!ownFacilityId || ownFacilityId !== facilityId) {
        throw new AppError(
          403,
          'You can only manage departments for your assigned facility',
          'FORBIDDEN_FACILITY'
        );
      }
    }
    const facility = await this.repo.findFacilityById(facilityId);
    if (!facility) {
      throw new AppError(404, 'Healthcare facility not found', 'FACILITY_NOT_FOUND');
    }
    return this.repo.createDepartment({ facilityId, name, description });
  }

  async listDepartmentsForAdmin(adminUserId: string) {
    if (!this.repo.findStaffFacilityId) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const facilityId = await this.repo.findStaffFacilityId(adminUserId);
    if (!facilityId) {
      throw new AppError(403, 'Facility administrator is not assigned to any facility', 'NO_FACILITY_ASSIGNMENT');
    }
    const departments = this.repo.listDepartmentsForAdmin
      ? await this.repo.listDepartmentsForAdmin(facilityId)
      : await this.repo.listDepartmentsByFacility(facilityId);
    return { facilityId, departments };
  }

  async updateDepartment(
    input: {
      facilityId: string;
      departmentId: string;
      name?: string;
      description?: string | null;
      isActive?: boolean;
    },
    adminUserId: string
  ) {
    const facility = await this.getMyFacility(adminUserId);
    if (facility.facilityId !== input.facilityId) {
      throw new AppError(403, 'You can only manage departments for your assigned facility', 'FORBIDDEN_FACILITY');
    }
    if (!this.repo.updateDepartment) {
      throw new AppError(501, 'Department updates are not supported', 'NOT_SUPPORTED');
    }
    const department = await this.repo.updateDepartment(input);
    if (!department) {
      throw new AppError(404, 'Department not found', 'DEPARTMENT_NOT_FOUND');
    }
    return department;
  }

  async listAllForAdmin() {
    if (!this.repo.listAllFacilities) return [];
    return this.repo.listAllFacilities();
  }

  async getFacilityAdminOverview(facilityId: string) {
    if (!this.repo.getFacilityAdminOverview) {
      throw new AppError(501, 'Facility overview is not supported', 'NOT_SUPPORTED');
    }
    const overview = await this.repo.getFacilityAdminOverview(facilityId);
    if (!overview) throw new AppError(404, 'Healthcare facility not found', 'FACILITY_NOT_FOUND');
    return overview;
  }

  async listFacilityDepartmentsForSystemAdmin(facilityId: string) {
    const facility = await this.repo.findFacilityById(facilityId);
    if (!facility) throw new AppError(404, 'Healthcare facility not found', 'FACILITY_NOT_FOUND');
    return this.repo.listDepartmentsForAdmin
      ? this.repo.listDepartmentsForAdmin(facilityId)
      : this.repo.listDepartmentsByFacility(facilityId);
  }

  async getMyFacility(userId: string) {
    if (!this.repo.findStaffFacilityId) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const facilityId = await this.repo.findStaffFacilityId(userId);
    if (!facilityId) {
      throw new AppError(
        403,
        'Account is not assigned to a healthcare facility',
        'NO_FACILITY_ASSIGNMENT'
      );
    }
    return this.getById(facilityId);
  }

  async createFacilityWithAdmin(input: {
    name: string;
    nameAmharic?: string;
    efdaLicenseNumber?: string;
    facilityType: string;
    region: string;
    city: string;
    subCity?: string;
    address: string;
    latitude?: number;
    longitude?: number;
    phone?: string;
    operatingHours?: string;
    logoUrl?: string;
    coverImageUrl?: string;
    about?: string;
    email?: string;
    services?: string;
    departments?: Array<{ name: string }>;
    missedGraceMinutes?: number | null;
    noShowCooldownThreshold?: number | null;
    noShowCooldownWindowHours?: number | null;
    depositRequired?: boolean;
    verifiedBy?: string;
    admin?: {
      fullName: string;
      title?: string;
      email: string;
      phone: string;
      password: string;
    };
  }) {
    if (!this.repo.createFacilityWithAdmin) {
      return this.repo.createFacility(input);
    }
    let adminData:
      | {
          fullName: string;
          title?: string;
          email: string;
          phoneE164: string;
          passwordHash: string;
        }
      | undefined;
    if (input.admin) {
      const phoneE164 = normalizeEthiopianPhone(input.admin.phone);
      if (!phoneE164) {
        throw new AppError(400, 'Invalid Ethiopian phone number', 'INVALID_PHONE');
      }
      adminData = {
        fullName: input.admin.fullName,
        title: input.admin.title,
        email: input.admin.email,
        phoneE164,
        passwordHash: await hashPassword(input.admin.password),
      };
    }
    return this.repo.createFacilityWithAdmin({
      ...input,
      admin: adminData,
    });
  }

  async updateFacility(
    facilityId: string,
    patch: {
      name?: string;
      facilityType?: string;
      region?: string;
      city?: string;
      subCity?: string | null;
      address?: string;
      phone?: string | null;
      operatingHours?: string | null;
      logoUrl?: string | null;
      coverImageUrl?: string | null;
      about?: string | null;
      email?: string | null;
      services?: string | null;
      missedGraceMinutes?: number | null;
      noShowCooldownThreshold?: number | null;
      noShowCooldownWindowHours?: number | null;
      depositRequired?: boolean;
      approvalPolicy?: ApprovalPolicy;
    },
    actor: { userId: string; role: string }
  ) {
    if (actor.role === 'FACILITY_ADMIN' && this.repo.findStaffFacilityId) {
      const ownFacilityId = await this.repo.findStaffFacilityId(actor.userId);
      if (!ownFacilityId || ownFacilityId !== facilityId) {
        throw new AppError(
          403,
          'You can only update your assigned facility',
          'FORBIDDEN_FACILITY'
        );
      }
    }
    if (!this.repo.updateFacility) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const updated = await this.repo.updateFacility(facilityId, patch);
    if (!updated) {
      throw new AppError(404, 'Healthcare facility not found', 'FACILITY_NOT_FOUND');
    }
    return updated;
  }

  async setFacilityActive(facilityId: string, isActive: boolean) {
    if (!this.repo.setFacilityActive) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const updated = await this.repo.setFacilityActive(facilityId, isActive);
    if (!updated) {
      throw new AppError(404, 'Healthcare facility not found', 'FACILITY_NOT_FOUND');
    }
    return updated;
  }

  async assignFacilityAdmin(
    facilityId: string,
    input: { fullName: string; title?: string; email: string; phone: string; password: string }
  ) {
    const facility = await this.repo.findFacilityById(facilityId);
    if (!facility) {
      throw new AppError(404, 'Healthcare facility not found', 'FACILITY_NOT_FOUND');
    }
    if (!this.repo.assignFacilityAdmin) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const phoneE164 = normalizeEthiopianPhone(input.phone);
    if (!phoneE164) {
      throw new AppError(400, 'Invalid Ethiopian phone number', 'INVALID_PHONE');
    }
    return this.repo.assignFacilityAdmin({
      facilityId,
      fullName: input.fullName,
      title: input.title,
      email: input.email,
      phoneE164,
      passwordHash: await hashPassword(input.password),
    });
  }
}
