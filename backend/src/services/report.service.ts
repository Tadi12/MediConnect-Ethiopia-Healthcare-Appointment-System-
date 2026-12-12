import { Pool } from 'pg';

export interface FacilitySummaryReport {
  facilityId: string;
  totalBookings: number;
  confirmedCount: number;
  checkedInCount: number;
  completedCount: number;
  missedCount: number;
  cancelledCount: number;
  approvalRatePct: number;
  checkInRatePct: number;
  noShowRatePct: number;
  departmentBreakdown: Array<{ name: string; appointmentCount: number }>;
}

export interface ReportRepository {
  getFacilitySummary(
    facilityId: string,
    fromDate?: string,
    toDate?: string
  ): Promise<FacilitySummaryReport>;
  logExportAudit(input: {
    actorUserId: string;
    facilityId: string;
    format: 'csv' | 'pdf';
  }): Promise<void>;
}

export class PostgresReportRepository implements ReportRepository {
  constructor(private readonly pool: Pool) {}

  async getFacilitySummary(
    facilityId: string,
    fromDate?: string,
    toDate?: string
  ): Promise<FacilitySummaryReport> {
    const params: unknown[] = [facilityId];
    const conds = [`facility_id = $1`];
    if (fromDate) {
      params.push(fromDate);
      conds.push(`appointment_date >= $${params.length}`);
    }
    if (toDate) {
      params.push(toDate);
      conds.push(`appointment_date <= $${params.length}`);
    }

    const res = await this.pool.query(
      `SELECT
         COUNT(*)::int AS total,
         COUNT(*) FILTER (WHERE status IN ('Confirmed', 'Checked-In', 'Completed', 'Missed'))::int AS confirmed_all,
         COUNT(*) FILTER (WHERE status IN ('Checked-In', 'Completed'))::int AS checked_in_all,
         COUNT(*) FILTER (WHERE status = 'Completed')::int AS completed,
         COUNT(*) FILTER (WHERE status = 'Missed')::int AS missed,
         COUNT(*) FILTER (WHERE status = 'Cancelled')::int AS cancelled
       FROM appointments
       WHERE ${conds.join(' AND ')}`,
      params
    );

    const row = res.rows[0] || {};
    const total = Number(row.total ?? 0);
    const confirmedAll = Number(row.confirmed_all ?? 0);
    const checkedInAll = Number(row.checked_in_all ?? 0);
    const completed = Number(row.completed ?? 0);
    const missed = Number(row.missed ?? 0);
    const cancelled = Number(row.cancelled ?? 0);

    const departmentConds = ['a.facility_id = $1'];
    if (fromDate) departmentConds.push(`a.appointment_date >= $2`);
    if (toDate) departmentConds.push(`a.appointment_date <= $${params.length}`);
    const departmentRes = await this.pool.query<{ name: string; appointment_count: number }>(
      `SELECT dep.name, COUNT(*)::int AS appointment_count
       FROM appointments a
       JOIN doctors doc ON doc.doctor_id = a.doctor_id
       JOIN departments dep ON dep.department_id = doc.department_id AND dep.facility_id = a.facility_id
       WHERE ${departmentConds.join(' AND ')}
       GROUP BY dep.department_id, dep.name
       ORDER BY appointment_count DESC, dep.name ASC`,
      params
    );

    return {
      facilityId,
      totalBookings: total,
      confirmedCount: confirmedAll,
      checkedInCount: checkedInAll,
      completedCount: completed,
      missedCount: missed,
      cancelledCount: cancelled,
      approvalRatePct: total > 0 ? Number(((confirmedAll / total) * 100).toFixed(1)) : 0,
      checkInRatePct:
        confirmedAll > 0
          ? Number(((checkedInAll / confirmedAll) * 100).toFixed(1))
          : 0,
      noShowRatePct:
        confirmedAll > 0 ? Number(((missed / confirmedAll) * 100).toFixed(1)) : 0,
      departmentBreakdown: departmentRes.rows.map((department) => ({
        name: department.name,
        appointmentCount: Number(department.appointment_count),
      })),
    };
  }

  async logExportAudit(input: {
    actorUserId: string;
    facilityId: string;
    format: 'csv' | 'pdf';
  }): Promise<void> {
    await this.pool.query(
      `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
       VALUES ($1, 'REPORT_EXPORT', 'FACILITY_REPORT', $2, $3)`,
      [
        input.actorUserId,
        input.facilityId,
        JSON.stringify({ format: input.format }),
      ]
    );
  }
}

export class ReportService {
  constructor(private readonly repo: ReportRepository) {}

  async getFacilitySummary(
    facilityId: string,
    fromDate?: string,
    toDate?: string
  ) {
    return this.repo.getFacilitySummary(facilityId, fromDate, toDate);
  }

  async exportFacilityReport(input: {
    facilityId: string;
    actorUserId: string;
    format: 'csv' | 'pdf';
    fromDate?: string;
    toDate?: string;
  }): Promise<{ contentType: string; filename: string; content: Buffer }> {
    const summary = await this.repo.getFacilitySummary(
      input.facilityId,
      input.fromDate,
      input.toDate
    );

    await this.repo.logExportAudit({
      actorUserId: input.actorUserId,
      facilityId: input.facilityId,
      format: input.format,
    });

    if (input.format === 'csv') {
      const header =
      'facilityId,totalBookings,confirmedCount,checkedInCount,completedCount,missedCount,cancelledCount,approvalRatePct,checkInRatePct,noShowRatePct';
      const row = [
        summary.facilityId,
        summary.totalBookings,
        summary.confirmedCount,
        summary.checkedInCount,
        summary.completedCount,
        summary.missedCount,
        summary.cancelledCount,
        summary.approvalRatePct,
        summary.checkInRatePct,
        summary.noShowRatePct,
      ].join(',');

      return {
        contentType: 'text/csv; charset=utf-8',
        filename: `facility-report-${input.facilityId}.csv`,
        content: Buffer.from(`${header}\n${row}\n`, 'utf8'),
      };
    }

    // Minimal valid PDF 1.4 summary document
    const lines = [
      `MediConnect Ethiopia - Facility Operational Summary`,
      `Facility ID: ${summary.facilityId}`,
      `Total Bookings: ${summary.totalBookings}`,
      `Confirmed: ${summary.confirmedCount} | Checked-In: ${summary.checkedInCount}`,
      `Completed: ${summary.completedCount} | Missed: ${summary.missedCount} | Cancelled: ${summary.cancelledCount}`,
      `Approval Rate: ${summary.approvalRatePct}% | Check-In Rate: ${summary.checkInRatePct}% | No-Show Rate: ${summary.noShowRatePct}%`,
    ];
    const pdfContent = `%PDF-1.4\n1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R >> endobj\n4 0 obj << /Length ${lines.join(' ').length + 40} >> stream\nBT /F1 12 Tf 50 740 Td (${lines.join(' | ')}) Tj ET\nendstream endobj\ntrailer << /Root 1 0 R >>\n%%EOF\n`;

    return {
      contentType: 'application/pdf',
      filename: `facility-report-${input.facilityId}.pdf`,
      content: Buffer.from(pdfContent, 'utf8'),
    };
  }
}
