import PDFDocument from 'pdfkit';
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

    const content = await buildFacilityReportPdf(summary, {
      fromDate: input.fromDate,
      toDate: input.toDate,
    });

    return {
      contentType: 'application/pdf',
      filename: `facility-report-${input.facilityId}.pdf`,
      content,
    };
  }
}

type PdfDoc = InstanceType<typeof PDFDocument>;

const PDF_TEAL = '#0f766e';
const PDF_TEXT = '#111827';
const PDF_MUTED = '#6b7280';
const PDF_ZEBRA = '#f3f4f6';
const PDF_BORDER = '#d1d5db';

function drawTable(
  doc: PdfDoc,
  headers: string[],
  rows: string[][],
  columnProportions: number[],
  alignments: Array<'left' | 'right'>
): void {
  const left = doc.page.margins.left;
  const contentWidth =
    doc.page.width - doc.page.margins.left - doc.page.margins.right;
  const columnWidths = columnProportions.map((p) => p * contentWidth);
  const bottomLimit =
    doc.page.height - doc.page.margins.bottom - 24;
  const rowHeight = 20;
  const padX = 8;

  let y = doc.y;

  const drawHeader = () => {
    doc
      .rect(left, y, contentWidth, rowHeight)
      .fillColor(PDF_TEAL)
      .fill();
    doc.font('Helvetica-Bold').fontSize(10).fillColor('#ffffff');
    let x = left;
    headers.forEach((header, i) => {
      doc.text(header, x + padX, y + 6, {
        width: columnWidths[i] - padX * 2,
        align: alignments[i],
        lineBreak: false,
        ellipsis: true,
      });
      x += columnWidths[i];
    });
    y += rowHeight;
  };

  drawHeader();

  rows.forEach((row, index) => {
    if (y + rowHeight > bottomLimit) {
      doc.addPage();
      y = doc.page.margins.top;
      drawHeader();
    }
    if (index % 2 === 1) {
      doc
        .rect(left, y, contentWidth, rowHeight)
        .fillColor(PDF_ZEBRA)
        .fill();
    }
    doc.font('Helvetica').fontSize(10).fillColor(PDF_TEXT);
    let x = left;
    row.forEach((cell, i) => {
      doc.text(cell, x + padX, y + 6, {
        width: columnWidths[i] - padX * 2,
        align: alignments[i],
        lineBreak: false,
        ellipsis: true,
      });
      x += columnWidths[i];
    });
    doc
      .moveTo(left, y + rowHeight)
      .lineTo(left + contentWidth, y + rowHeight)
      .strokeColor(PDF_BORDER)
      .lineWidth(0.5)
      .stroke();
    y += rowHeight;
  });

  doc.x = left;
  doc.y = y + 12;
}

function buildFacilityReportPdf(
  summary: FacilitySummaryReport,
  range: { fromDate?: string; toDate?: string }
): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    const doc = new PDFDocument({
      size: 'A4',
      margins: { top: 48, bottom: 48, left: 48, right: 48 },
      bufferPages: true,
      info: {
        Title: 'MediConnect Ethiopia - Facility Operational Summary',
        Author: 'MediConnect Ethiopia',
        Subject: `Facility report ${summary.facilityId}`,
      },
    });
    const chunks: Buffer[] = [];
    doc.on('data', (chunk: Buffer) => chunks.push(chunk));
    doc.on('end', () => resolve(Buffer.concat(chunks)));
    doc.on('error', reject);

    const left = doc.page.margins.left;
    const contentWidth =
      doc.page.width - doc.page.margins.left - doc.page.margins.right;
    const generatedAt = new Date().toISOString();
    const period =
      range.fromDate || range.toDate
        ? `${range.fromDate ?? '...'} to ${range.toDate ?? '...'}`
        : 'All time';

    doc
      .rect(0, 0, doc.page.width, 64)
      .fillColor(PDF_TEAL)
      .fill();
    doc
      .font('Helvetica-Bold')
      .fontSize(18)
      .fillColor('#ffffff')
      .text('MediConnect Ethiopia', left, 16);
    doc
      .font('Helvetica')
      .fontSize(11)
      .text('Facility Operational Summary', left, 40);
    doc.y = 84;

    doc.font('Helvetica').fontSize(10).fillColor(PDF_TEXT);
    doc.text(`Facility ID: ${summary.facilityId}`);
    doc.text(`Generated: ${generatedAt}`);
    doc.text(`Period: ${period}`);
    doc.moveDown(1);

    doc.font('Helvetica-Bold').fontSize(13).fillColor(PDF_TEXT);
    doc.text('Summary');
    doc.moveDown(0.4);
    drawTable(
      doc,
      ['Metric', 'Value'],
      [
        ['Total Bookings', String(summary.totalBookings)],
        ['Confirmed', String(summary.confirmedCount)],
        ['Checked-In', String(summary.checkedInCount)],
        ['Completed', String(summary.completedCount)],
        ['Missed', String(summary.missedCount)],
        ['Cancelled', String(summary.cancelledCount)],
        ['Approval Rate', `${summary.approvalRatePct}%`],
        ['Check-In Rate', `${summary.checkInRatePct}%`],
        ['No-Show Rate', `${summary.noShowRatePct}%`],
      ],
      [0.7, 0.3],
      ['left', 'right']
    );

    doc.font('Helvetica-Bold').fontSize(13).fillColor(PDF_TEXT);
    doc.text('Appointments by Department');
    doc.moveDown(0.4);
    if ((summary.departmentBreakdown ?? []).length === 0) {
      doc
        .font('Helvetica')
        .fontSize(10)
        .fillColor(PDF_MUTED)
        .text('No department data for this period.');
      doc.moveDown(0.5);
    } else {
      drawTable(
        doc,
        ['Department', 'Appointments'],
        summary.departmentBreakdown?.map((d) => [
          d.name,
          String(d.appointmentCount),
        ]),
        [0.75, 0.25],
        ['left', 'right']
      );
    }

    const pageRange = doc.bufferedPageRange();
    for (let i = 0; i < pageRange.count; i += 1) {
      doc.switchToPage(pageRange.start + i);
      // Footer sits below the bottom margin; disable the flow page-break
      // trigger or pdfkit spills it onto a fresh page.
      doc.page.margins.bottom = 0;
      doc
        .font('Helvetica')
        .fontSize(8)
        .fillColor(PDF_MUTED)
        .text(
          `MediConnect Ethiopia - Facility Report ${summary.facilityId} - Page ${
            i + 1
          } of ${pageRange.count}`,
          left,
          doc.page.height - 36,
          { width: contentWidth, align: 'center', lineBreak: false }
        );
    }

    doc.end();
  });
}
