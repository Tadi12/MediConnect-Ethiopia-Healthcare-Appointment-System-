import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import zlib from 'node:zlib';
import {
  FacilitySummaryReport,
  ReportRepository,
  ReportService,
} from '../src/services/report.service';

class FakeReportRepository implements ReportRepository {
  public exportAudits: { actorUserId: string; facilityId: string; format: string }[] = [];

  constructor(private readonly summary: FacilitySummaryReport) {}

  async getFacilitySummary(
    _facilityId: string,
    _fromDate?: string,
    _toDate?: string
  ): Promise<FacilitySummaryReport> {
    return this.summary;
  }

  async logExportAudit(input: {
    actorUserId: string;
    facilityId: string;
    format: 'csv' | 'pdf';
  }): Promise<void> {
    this.exportAudits.push(input);
  }
}

const FACILITY_ID = '22222222-2222-2222-2222-222222222222';

function makeSummary(
  overrides: Partial<FacilitySummaryReport> = {}
): FacilitySummaryReport {
  return {
    facilityId: FACILITY_ID,
    totalBookings: 42,
    confirmedCount: 35,
    checkedInCount: 30,
    completedCount: 28,
    missedCount: 5,
    cancelledCount: 7,
    approvalRatePct: 83.3,
    checkInRatePct: 85.7,
    noShowRatePct: 14.3,
    departmentBreakdown: [
      { name: 'Cardiology', appointmentCount: 20 },
      { name: 'Pediatrics', appointmentCount: 12 },
    ],
    ...overrides,
  };
}

/** Inflates every content stream and decodes pdfkit's hex-encoded text. */
function extractText(pdf: Buffer): string {
  const raw = pdf.toString('latin1');
  const contents: string[] = [];
  const streamRe = /stream\r?\n([\s\S]*?)\r?\nendstream/g;
  let match: RegExpExecArray | null;
  while ((match = streamRe.exec(raw)) !== null) {
    const bytes = Buffer.from(match[1], 'latin1');
    try {
      contents.push(zlib.inflateSync(bytes).toString('latin1'));
    } catch {
      contents.push(match[1]);
    }
  }
  let text = '';
  const hexRe = /<([0-9a-fA-F]+)>/g;
  let hex: RegExpExecArray | null;
  const content = contents.join('\n');
  while ((hex = hexRe.exec(content)) !== null) {
    text += Buffer.from(hex[1], 'hex').toString('latin1');
  }
  return text;
}

describe('PDF facility report export', () => {
  it('produces a structurally valid PDF with formatted tables', async () => {
    const repo = new FakeReportRepository(makeSummary());
    const service = new ReportService(repo);

    const file = await service.exportFacilityReport({
      facilityId: FACILITY_ID,
      actorUserId: 'actor-1',
      format: 'pdf',
      fromDate: '2026-12-01',
      toDate: '2026-12-31',
    });

    assert.equal(file.contentType, 'application/pdf');
    assert.equal(file.filename, `facility-report-${FACILITY_ID}.pdf`);
    assert.ok(file.content.length > 2000);

    const raw = file.content.toString('latin1');
    assert.ok(raw.startsWith('%PDF-'), 'missing PDF header');
    assert.match(raw, /%%EOF\s*$/);
    assert.match(raw, /\/Type \/Catalog/);
    assert.match(raw, /\/Count 1/);

    const text = extractText(file.content);
    assert.match(text, /MediConnect Ethiopia/);
    assert.match(text, new RegExp(FACILITY_ID.replace(/-/g, '\\-')));
    assert.match(text, /2026-12-01 to 2026-12-31/);
    // Summary metrics table (cells concatenate in draw order)
    assert.match(text, /Total Bookings42/);
    assert.match(text, /Approval Rate/);
    assert.match(text, /83\.3%/);
    assert.match(text, /No-Show Rate/);
    // Department breakdown table
    assert.match(text, /Appointments by Department/);
    assert.match(text, /Cardiology/);
    assert.match(text, /Pediatrics/);

    assert.deepEqual(repo.exportAudits, [
      { actorUserId: 'actor-1', facilityId: FACILITY_ID, format: 'pdf' },
    ]);
  });

  it('spans multiple pages for long department breakdowns', async () => {
    const departments = Array.from({ length: 80 }, (_, i) => ({
      name: `Department ${i}`,
      appointmentCount: 100 - i,
    }));
    const repo = new FakeReportRepository(
      makeSummary({ departmentBreakdown: departments })
    );
    const service = new ReportService(repo);

    const file = await service.exportFacilityReport({
      facilityId: FACILITY_ID,
      actorUserId: 'actor-1',
      format: 'pdf',
    });

    const raw = file.content.toString('latin1');
    const countMatch = raw.match(/\/Type \/Pages[^>]*\/Count (\d+)/);
    assert.ok(countMatch, 'page tree with /Count not found');
    assert.ok(
      Number(countMatch[1]) >= 2,
      `expected >= 2 pages, got ${countMatch[1]}`
    );

    const text = extractText(file.content);
    assert.match(text, /Department 79/);
    assert.match(text, /Page \d+ of \d+/);
  });

  it('notes when there is no department data', async () => {
    const repo = new FakeReportRepository(
      makeSummary({ departmentBreakdown: [] })
    );
    const service = new ReportService(repo);

    const file = await service.exportFacilityReport({
      facilityId: FACILITY_ID,
      actorUserId: 'actor-1',
      format: 'pdf',
    });

    assert.match(
      extractText(file.content),
      /No department data for this period\./
    );
  });
});
