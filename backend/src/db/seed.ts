import { hashPassword } from '../utils/crypto';
import { pool, withTransaction } from './pool';

export async function seedDatabase(): Promise<void> {
  const defaultPasswordHash = await hashPassword('Password123!');

  await withTransaction(async (client) => {
    // 1. Seed System Admin, Facility Admin, Doctor, and Check-In Staff (idempotent)
    await client.query(
      `INSERT INTO users (phone_e164, email, password_hash, role, is_email_verified, is_phone_verified)
       VALUES
         ('+251911000001', 'admin@mediconnect.et', $1, 'SYSTEM_ADMIN', TRUE, TRUE),
         ('+251911000002', 'facadmin@mediconnect.et', $1, 'FACILITY_ADMIN', TRUE, TRUE),
         ('+251911000003', 'doctor@mediconnect.et', $1, 'DOCTOR', TRUE, TRUE),
         ('+251911000004', 'checkin@mediconnect.et', $1, 'CHECK_IN_STAFF', TRUE, TRUE)
       ON CONFLICT (email) DO NOTHING`,
      [defaultPasswordHash]
    );

    const adminRes = await client.query<{ user_id: string }>(
      `SELECT user_id FROM users WHERE email = 'admin@mediconnect.et'`
    );
    const adminUserId = adminRes.rows[0].user_id;

    const docUserRes = await client.query<{ user_id: string }>(
      `SELECT user_id FROM users WHERE email = 'doctor@mediconnect.et'`
    );
    const doctorUserId = docUserRes.rows[0].user_id;

    // 2. Seed Bilingual Specializations (English & Amharic)
    const specs = [
      ['General Practice', 'ጠቅላላ ሕክምና', 'Primary care and general consultations'],
      ['Pediatrics', 'የሕፃናት ሕክምና', 'Child and adolescent healthcare'],
      ['Cardiology', 'የልብ ሕክምና', 'Heart and cardiovascular care'],
      ['Obstetrics & Gynecology', 'የማህፀንና ፅንስ ሕክምና', 'Women health and maternity care'],
      ['Dermatology', 'የቆዳ ሕክምና', 'Skin, hair, and nail care'],
      ['Internal Medicine', 'የውስጥ ደዌ ሕክምና', 'Adult medical diagnosis and treatment'],
    ];

    for (const [nameEn, nameAm, desc] of specs) {
      await client.query(
        `INSERT INTO specializations (name_en, name_am, description)
         VALUES ($1, $2, $3)
         ON CONFLICT (name_en) DO NOTHING`,
        [nameEn, nameAm, desc]
      );
    }

    const cardioRes = await client.query<{ specialization_id: string }>(
      `SELECT specialization_id FROM specializations WHERE name_en = 'Cardiology'`
    );
    const cardioId = cardioRes.rows[0].specialization_id;

    // 3. Seed Sample Verified Healthcare Facility in Addis Ababa
    let facilityId: string;
    const existingFacility = await client.query<{ facility_id: string }>(
      `SELECT facility_id FROM healthcare_facilities WHERE name = 'Black Lion Specialized Hospital'`
    );

    if (existingFacility.rowCount === 0) {
      const facRes = await client.query<{ facility_id: string }>(
        `INSERT INTO healthcare_facilities (
          verified_by, name, facility_type, region, city, sub_city, address,
          latitude, longitude, phone, operating_hours, approval_policy, verification_status
        ) VALUES (
          $1, 'Black Lion Specialized Hospital', 'Public Referral Hospital',
          'Addis Ababa', 'Addis Ababa', 'Lideta', 'Churchill Ave, Addis Ababa',
          9.0205000, 38.7495000, '+251115511211', 'Mon-Sat 08:00-17:00',
          'AUTO_CONFIRM', 'VERIFIED'
        ) RETURNING facility_id`,
        [adminUserId]
      );
      facilityId = facRes.rows[0].facility_id;
    } else {
      facilityId = existingFacility.rows[0].facility_id;
    }

    await client.query(
      `INSERT INTO departments (facility_id, name, description)
       VALUES ($1, 'Outpatient Department (OPD)', 'General outpatient consultations'),
              ($1, 'Cardiology Unit', 'Specialized cardiac clinic')
       ON CONFLICT (facility_id, name) DO NOTHING`,
      [facilityId]
    );

    const deptRes = await client.query<{ department_id: string }>(
      `SELECT department_id FROM departments WHERE facility_id = $1 AND name = 'Cardiology Unit'`,
      [facilityId]
    );
    const deptId = deptRes.rows[0].department_id;

    // 4. Seed Sample Doctor & Weekly Schedules (Mon-Sat 09:00-17:00, lunch 12:00-13:00, 30m)
    const existingDoc = await client.query<{ doctor_id: string }>(
      `SELECT doctor_id FROM doctors WHERE user_id = $1`,
      [doctorUserId]
    );

    let doctorId: string;
    if (existingDoc.rowCount === 0) {
      const docRes = await client.query<{ doctor_id: string }>(
        `INSERT INTO doctors (
          user_id, facility_id, department_id, specialization_id,
          full_name, qualification, license_number, consultation_fee_etb, bio
        ) VALUES (
          $1, $2, $3, $4,
          'Dr. Selamawit Tadesse', 'MD, Consultant Cardiologist', 'ET-MD-9001', 500.00,
          'Senior cardiologist specializing in preventive and clinical cardiology.'
        ) RETURNING doctor_id`,
        [doctorUserId, facilityId, deptId, cardioId]
      );
      doctorId = docRes.rows[0].doctor_id;

      for (const day of [1, 2, 3, 4, 5, 6]) {
        await client.query(
          `INSERT INTO doctor_schedules (
            doctor_id, facility_id, day_of_week, start_time, end_time,
            break_start, break_end, slot_duration_min
          ) VALUES ($1, $2, $3, '09:00', '17:00', '12:00', '13:00', 30)`,
          [doctorId, facilityId, day]
        );
      }
    }

    // 5. Link Facility Admin & Check-In Staff to Black Lion Specialized Hospital
    await client.query(
      `INSERT INTO facility_staff (user_id, facility_id, full_name, role)
       SELECT u.user_id, $1,
         CASE WHEN u.role = 'FACILITY_ADMIN' THEN 'Black Lion Facility Admin'
              ELSE 'Black Lion Reception Desk' END,
         u.role
       FROM users u
       WHERE u.email IN ('facadmin@mediconnect.et', 'checkin@mediconnect.et')
       ON CONFLICT (user_id) DO NOTHING`,
      [facilityId]
    );
  });
}

if (require.main === module) {
  seedDatabase()
    .then(() => {
      console.log('Database seeded successfully.');
      return pool.end();
    })
    .catch((err) => {
      console.error('Seed failed:', err);
      process.exit(1);
    });
}
