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
    description?: string
  ) {
    const facility = await this.repo.findFacilityById(facilityId);
    if (!facility) {
      throw new AppError(404, 'Healthcare facility not found', 'FACILITY_NOT_FOUND');
    }
    return this.repo.createDepartment({ facilityId, name, description });
  }
}
