import { pool, withTransaction } from './pool';

export async function seedDatabase(): Promise<void> {
  await withTransaction(async (client) => {
    // 1. Seed System Admin (idempotent)
    await client.query(`
      INSERT INTO users (phone_e164, email, password_hash, role, is_email_verified, is_phone_verified)
      VALUES ('+251911000001', 'admin@mediconnect.et', '$2b$12$placeholder_change_on_first_login', 'SYSTEM_ADMIN', TRUE, TRUE)
      ON CONFLICT (email) DO NOTHING;
    `);

    const adminRes = await client.query<{ user_id: string }>(
      `SELECT user_id FROM users WHERE email = 'admin@mediconnect.et'`
    );
    const adminUserId = adminRes.rows[0].user_id;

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

    // 3. Seed Sample Verified Healthcare Facilities in Addis Ababa
    const existingFacility = await client.query(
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
          'MANUAL', 'VERIFIED'
        ) RETURNING facility_id`,
        [adminUserId]
      );
      const facilityId = facRes.rows[0].facility_id;

      await client.query(
        `INSERT INTO departments (facility_id, name, description)
         VALUES ($1, 'Outpatient Department (OPD)', 'General outpatient consultations'),
                ($1, 'Cardiology Unit', 'Specialized cardiac clinic')
         ON CONFLICT (facility_id, name) DO NOTHING`,
        [facilityId]
      );
    }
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
