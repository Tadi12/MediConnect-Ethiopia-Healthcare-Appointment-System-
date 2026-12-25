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

    // 3. Seed verified healthcare facilities in Addis Ababa.
    // Image paths are served by the API from backend/uploads/facilities.
    type SeedFacility = {
      name: string;
      nameAmharic?: string;
      facilityType: string;
      subCity: string;
      address: string;
      latitude: number;
      longitude: number;
      phone?: string;
      email?: string;
      operatingHours: string;
      logoUrl?: string;
      coverImageUrl?: string;
      about: string;
      services: string;
      departments: string[];
    };

    const facilities: SeedFacility[] = [
      {
        name: 'Black Lion Specialized Hospital',
        nameAmharic: 'ጥቁር አንበሳ ስፔሻላይዝድ ሆስፒታል',
        facilityType: 'Public Referral Hospital',
        subCity: 'Lideta',
        address: 'Churchill Ave, Addis Ababa',
        latitude: 9.0205,
        longitude: 38.7495,
        phone: '+251115511211',
        operatingHours: '24/7 emergency · Mon-Sat 08:00-17:00 outpatient',
        about:
          'Ethiopia’s largest public referral and teaching hospital, providing advanced specialist care in Addis Ababa.',
        services:
          'Cardiology, internal medicine, surgery, oncology, radiology, laboratory, emergency',
        departments: [
          'Outpatient Department (OPD)',
          'Cardiology Unit',
          'Internal Medicine',
          'Surgery',
        ],
      },
      {
        name: "St. Paul's Hospital Millennium Medical College",
        nameAmharic: 'ቅዱስ ጳውሎስ ሆስፒታል ሚሊኒየም ሜዲካል ኮሌጅ',
        facilityType: 'Public Referral Hospital',
        subCity: 'Gulele',
        address: 'Swaziland Street, Gulele, Addis Ababa',
        latitude: 9.0474527,
        longitude: 38.7282612,
        phone: '+251112750125',
        email: 'info@sphmmc.edu.et',
        operatingHours: '24/7 emergency · Mon-Sat 08:00-17:00 outpatient',
        logoUrl: '/uploads/facilities/sphmmc-logo.png',
        coverImageUrl: '/uploads/facilities/sphmmc-cover.jpg',
        about:
          'A leading public referral hospital and medical college known for cardiac care, oncology and specialist training.',
        services:
          'Cardiology, oncology, surgery, maternity, pediatrics, radiology, laboratory, emergency',
        departments: [
          'Cardiology',
          'Oncology',
          'Obstetrics & Gynecology',
          'Pediatrics',
          'Surgery',
        ],
      },
      {
        name: 'Zewditu Memorial Hospital',
        nameAmharic: 'ዘውዲቱ መታሰቢያ ሆስፒታል',
        facilityType: 'Public Referral Hospital',
        subCity: 'Kirkos',
        address: 'Wendimeneh Street, Kirkos, Addis Ababa',
        latitude: 9.0185621,
        longitude: 38.7562463,
        phone: '+251115518085',
        operatingHours: '24/7 emergency · Mon-Sat 08:00-17:00 outpatient',
        about:
          'A long-established public hospital in central Addis Ababa offering maternal, child and general referral care.',
        services:
          'Maternity, pediatrics, internal medicine, surgery, radiology, laboratory, emergency',
        departments: [
          'Obstetrics & Gynecology',
          'Pediatrics',
          'Internal Medicine',
          'Surgery',
        ],
      },
      {
        name: 'Menelik II Referral Hospital',
        nameAmharic: 'ዳግማዊ ምኒልክ ሪፈራል ሆስፒታል',
        facilityType: 'Public Referral Hospital',
        subCity: 'Yeka',
        address: 'Russia Avenue, Yeka, Addis Ababa',
        latitude: 9.0385857,
        longitude: 38.7730556,
        operatingHours: '24/7 emergency · Mon-Sat 08:00-17:00 outpatient',
        about:
          'One of Addis Ababa’s oldest public referral hospitals, serving patients from across the city.',
        services:
          'Internal medicine, surgery, maternity, pediatrics, radiology, laboratory, emergency',
        departments: [
          'Internal Medicine',
          'Surgery',
          'Obstetrics & Gynecology',
          'Pediatrics',
        ],
      },
      {
        name: 'Yekatit 12 Hospital',
        nameAmharic: 'የካቲት 12 ሆስፒታል',
        facilityType: 'Public Referral Hospital',
        subCity: 'Gulele',
        address: 'Weatherall Street, Sidist Kilo, Addis Ababa',
        latitude: 9.0440833,
        longitude: 38.7603148,
        operatingHours: '24/7 emergency · Mon-Sat 08:00-17:00 outpatient',
        about:
          'A public referral hospital near Sidist Kilo providing emergency, maternal and specialist outpatient services.',
        services:
          'Internal medicine, surgery, pediatrics, maternity, radiology, laboratory, emergency',
        departments: [
          'Internal Medicine',
          'Pediatrics',
          'Obstetrics & Gynecology',
          'Surgery',
        ],
      },
      {
        name: 'ALERT Hospital',
        nameAmharic: 'አለርት ሆስፒታል',
        facilityType: 'Specialized Hospital',
        subCity: 'Kolfe Keranio',
        address: 'Ring Road, Kolfe Keranio, Addis Ababa',
        latitude: 8.9866113,
        longitude: 38.7119549,
        operatingHours: 'Mon-Fri 08:00-16:30',
        coverImageUrl: '/uploads/facilities/alert-cover.jpg',
        about:
          'A specialized public hospital and research centre known for leprosy, dermatology and rehabilitation care.',
        services:
          'Leprosy, dermatology, tuberculosis, rehabilitation, surgery, laboratory',
        departments: ['Dermatology', 'Rehabilitation', 'Surgery', 'Laboratory'],
      },
      {
        name: 'Hamlin Fistula Hospital',
        nameAmharic: 'ሃምሊን ፊስቱላ ሆስፒታል',
        facilityType: 'Specialized Hospital',
        subCity: 'Lideta',
        address: 'Ring Road, Lideta, Addis Ababa',
        latitude: 9.006954,
        longitude: 38.7151775,
        operatingHours: 'Mon-Fri 08:00-16:30',
        logoUrl: '/uploads/facilities/hamlin-logo.jpg',
        coverImageUrl: '/uploads/facilities/hamlin-cover.jpg',
        about:
          'The Addis Ababa Fistula Hospital provides free specialized surgical care and rehabilitation for women with obstetric fistula.',
        services:
          'Obstetric fistula, maternity, gynecology, surgery, rehabilitation, counseling',
        departments: [
          'Obstetric Fistula',
          'Obstetrics & Gynecology',
          'Surgery',
          'Rehabilitation',
        ],
      },
      {
        name: 'Amanuel Mental Specialized Hospital',
        nameAmharic: 'አማኑኤል ልዩ የአእምሮ ሆስፒታል',
        facilityType: 'Specialized Hospital',
        subCity: 'Addis Ketema',
        address: 'Congo Street, Amanuel area, Addis Ababa',
        latitude: 9.0288955,
        longitude: 38.7227359,
        phone: '+251112757715',
        operatingHours: '24/7 emergency · Mon-Fri 08:00-16:30 outpatient',
        logoUrl: '/uploads/facilities/amanuel-logo.png',
        about:
          'Ethiopia’s main public mental health referral hospital, offering psychiatric assessment, treatment and rehabilitation.',
        services:
          'Mental health, psychiatry, psychology, rehabilitation, counseling, emergency',
        departments: [
          'Psychiatry',
          'Psychology',
          'Rehabilitation',
          'Emergency',
        ],
      },
      {
        name: 'Kadisco General Hospital',
        nameAmharic: 'ካዲስኮ አጠቃላይ ሆስፒታል',
        facilityType: 'General Hospital',
        subCity: 'Bole',
        address: 'Gergi Giorgis, Bole, Addis Ababa',
        latitude: 8.9954956,
        longitude: 38.8143721,
        phone: '+251116298902',
        email: 'info@kadiscohospital.com',
        operatingHours: '24/7 emergency · Mon-Sat 08:00-18:00 outpatient',
        logoUrl: '/uploads/facilities/kadisco-logo.png',
        coverImageUrl: '/uploads/facilities/kadisco-cover.jpg',
        about:
          'A private general hospital in Bole offering cardiology, oncology, surgery and family health services.',
        services:
          'Cardiology, oncology, surgery, maternity, pediatrics, radiology, laboratory, emergency',
        departments: [
          'Cardiology',
          'Oncology',
          'Obstetrics & Gynecology',
          'Pediatrics',
          'Surgery',
        ],
      },
      {
        name: 'Nordic Medical Centre',
        nameAmharic: 'ኖርዲክ ሜዲካል ሴንተር',
        facilityType: 'General Hospital',
        subCity: 'Bole',
        address: 'Bole 1, Bole Michael area, Addis Ababa',
        latitude: 8.9844824,
        longitude: 38.7779038,
        phone: '+251929105653',
        email: 'info@nordicmedicalcentre.com',
        operatingHours:
          'Mon-Fri 08:00-18:00 · Sat 08:00-15:00 · 24/7 emergency',
        logoUrl: '/uploads/facilities/nordic-logo.png',
        coverImageUrl: '/uploads/facilities/nordic-cover.jpg',
        about:
          'A private medical centre in Bole providing family medicine, maternity, surgery and diagnostic services.',
        services:
          'Family medicine, pediatrics, obstetrics, gynecology, surgery, radiology, laboratory, emergency',
        departments: [
          'Family Medicine',
          'Pediatrics',
          'Obstetrics & Gynecology',
          'Surgery',
        ],
      },
      {
        name: 'Hallelujah General Hospital',
        nameAmharic: 'ሃሌሉያ አጠቃላይ ሆስፒታል',
        facilityType: 'General Hospital',
        subCity: 'Kirkos',
        address: 'Gotera Condominium, Debre Zeit Road, Addis Ababa',
        latitude: 8.9862269,
        longitude: 38.759041,
        phone: '+251114704242',
        email: 'info@hallelujahhospital.com',
        operatingHours: '24/7 emergency · Mon-Sat 08:00-18:00 outpatient',
        logoUrl: '/uploads/facilities/hallelujah-logo.png',
        coverImageUrl: '/uploads/facilities/hallelujah-cover.jpg',
        about:
          'A private general hospital near Gotera offering cardiac, maternal, pediatric and surgical care.',
        services:
          'Cardiology, maternity, pediatrics, surgery, radiology, laboratory, emergency',
        departments: [
          'Cardiology',
          'Obstetrics & Gynecology',
          'Pediatrics',
          'Surgery',
        ],
      },
      {
        name: 'Landmark General Hospital',
        nameAmharic: 'ላንድማርክ አጠቃላይ ሆስፒታል',
        facilityType: 'General Hospital',
        subCity: 'Kirkos',
        address: 'Mexico Square to Kerra, near Genet Hotel, Addis Ababa',
        latitude: 9.00575,
        longitude: 38.747557,
        phone: '+251115525463',
        email: 'contact@landmarkhospital.et',
        operatingHours: '24/7 emergency · Mon-Sat 08:00-18:00 outpatient',
        logoUrl: '/uploads/facilities/landmark-logo.jpg',
        coverImageUrl: '/uploads/facilities/landmark-cover.jpg',
        about:
          'A private general hospital between Mexico Square and Kerra offering cardiology, surgery and family health services.',
        services:
          'Cardiology, internal medicine, surgery, maternity, pediatrics, radiology, laboratory, emergency',
        departments: [
          'Cardiology',
          'Internal Medicine',
          'Obstetrics & Gynecology',
          'Pediatrics',
          'Surgery',
        ],
      },
      {
        name: 'Myungsung Christian Medical Center',
        nameAmharic: 'ሚዮንግሰንግ ክርስቲያናዊ ሜዲካል ሴንተር',
        facilityType: 'General Hospital',
        subCity: 'Bole',
        address: 'Gergi Giorgis, Bole, Addis Ababa',
        latitude: 8.9995735,
        longitude: 38.8079878,
        phone: '+251116295420',
        email: 'info@myungsung.org',
        operatingHours: '24/7',
        logoUrl: '/uploads/facilities/myungsung-logo.png',
        coverImageUrl: '/uploads/facilities/myungsung-cover.webp',
        about:
          'A private Christian medical center in Bole providing comprehensive inpatient, outpatient and emergency care.',
        services:
          'Cardiology, surgery, maternity, pediatrics, radiology, laboratory, emergency',
        departments: [
          'Internal Medicine',
          'Obstetrics & Gynecology',
          'Pediatrics',
          'Surgery',
        ],
      },
      {
        name: 'Bethzatha General Hospital',
        nameAmharic: 'ቤተዛታ አጠቃላይ ሆስፒታል',
        facilityType: 'General Hospital',
        subCity: 'Kirkos',
        address: 'Bole Road, near Stadium, Addis Ababa',
        latitude: 9.0095,
        longitude: 38.7555,
        phone: '+251902925592',
        operatingHours: '24/7 emergency · Mon-Sat 08:00-18:00 outpatient',
        logoUrl: '/uploads/facilities/bethzatha-logo.jpg',
        coverImageUrl: '/uploads/facilities/bethzatha-cover.jpg',
        about:
          'A private general hospital on Bole Road with inpatient, outpatient and specialist services.',
        services:
          'Internal medicine, surgery, maternity, pediatrics, dermatology, radiology, laboratory, emergency',
        departments: [
          'Internal Medicine',
          'Surgery',
          'Obstetrics & Gynecology',
          'Pediatrics',
          'Dermatology',
        ],
      },
      {
        name: 'Medhin Primary Hospital',
        nameAmharic: 'መድኅን ፕራይመሪ ሆስፒታል',
        facilityType: 'Primary Hospital',
        subCity: 'Piyassa',
        address: 'Woldia Piyassa',
        latitude: 11.8300866,
        longitude: 39.5994134,
        operatingHours: '24/7 emergency',
        about:
          'A private primary hospital in Woldia providing quality healthcare services, expert doctors and modern diagnostics.',
        services:
          'General medicine, surgery, maternity, pediatrics, radiology, laboratory, emergency',
        departments: [
          'General Practice',
          'Surgery',
          'Obstetrics & Gynecology',
          'Pediatrics',
          'Laboratory',
        ],
      },
    ];

    const facilityIds = new Map<string, string>();

    for (const facility of facilities) {
      const existing = await client.query<{ facility_id: string }>(
        `SELECT facility_id FROM healthcare_facilities WHERE name = $1`,
        [facility.name]
      );

      let seededFacilityId: string;
      if (existing.rowCount === 0) {
        const facRes = await client.query<{ facility_id: string }>(
          `INSERT INTO healthcare_facilities (
            verified_by, name, name_am, facility_type, region, city, sub_city, address,
            latitude, longitude, phone, email, operating_hours, logo_url, cover_image_url,
            about, services, approval_policy, verification_status
          ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, 'VERIFIED')
          RETURNING facility_id`,
          [
            adminUserId,
            facility.name,
            facility.nameAmharic ?? null,
            facility.facilityType,
            'Addis Ababa',
            'Addis Ababa',
            facility.subCity,
            facility.address,
            facility.latitude,
            facility.longitude,
            facility.phone ?? null,
            facility.email ?? null,
            facility.operatingHours,
            facility.logoUrl ?? null,
            facility.coverImageUrl ?? null,
            facility.about,
            facility.services,
            'AUTO_CONFIRM',
          ]
        );
        seededFacilityId = facRes.rows[0].facility_id;
      } else {
        seededFacilityId = existing.rows[0].facility_id;
        await client.query(
          `UPDATE healthcare_facilities
           SET name_am = COALESCE(name_am, $2),
               phone = COALESCE(phone, $3),
               email = COALESCE(email, $4),
               operating_hours = COALESCE(operating_hours, $5),
               logo_url = COALESCE(logo_url, $6),
               cover_image_url = COALESCE(cover_image_url, $7),
               about = COALESCE(about, $8),
               services = COALESCE(services, $9),
               updated_at = NOW()
           WHERE facility_id = $1`,
          [
            seededFacilityId,
            facility.nameAmharic ?? null,
            facility.phone ?? null,
            facility.email ?? null,
            facility.operatingHours,
            facility.logoUrl ?? null,
            facility.coverImageUrl ?? null,
            facility.about,
            facility.services,
          ]
        );
      }

      facilityIds.set(facility.name, seededFacilityId);

      for (const department of facility.departments) {
        await client.query(
          `INSERT INTO departments (facility_id, name)
           VALUES ($1, $2)
           ON CONFLICT (facility_id, name) DO NOTHING`,
          [seededFacilityId, department]
        );
      }
    }

    // Enable consultation deposits and reception review for Black Lion so payment
    // is available only after reception approves the booking.
    await client.query(
      `UPDATE healthcare_facilities
       SET deposit_required = TRUE,
           approval_policy = 'MANUAL',
           updated_at = NOW()
       WHERE name = 'Black Lion Specialized Hospital'`
    );

    // Instant-confirm hospitals require the consultation deposit to confirm the
    // booking, so enable deposits for all AUTO_CONFIRM facilities.
    await client.query(
      `UPDATE healthcare_facilities
       SET deposit_required = TRUE,
           updated_at = NOW()
       WHERE approval_policy = 'AUTO_CONFIRM'`
    );

    const facilityId = facilityIds.get('Black Lion Specialized Hospital')!;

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
          full_name, qualification, license_number, consultation_fee_etb, bio,
          profile_picture_url
        ) VALUES (
          $1, $2, $3, $4,
          'Dr. Selamawit Tadesse', 'MD, Consultant Cardiologist', 'ET-MD-9001', 500.00,
          'Senior cardiologist specializing in preventive and clinical cardiology.',
          '/uploads/avatars/doctors/selamawit-tadesse.jpg'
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
    } else {
      doctorId = existingDoc.rows[0].doctor_id;
      await client.query(
        `UPDATE doctors
         SET profile_picture_url = COALESCE(profile_picture_url, $2)
         WHERE doctor_id = $1`,
        [doctorId, '/uploads/avatars/doctors/selamawit-tadesse.jpg']
      );
    }

    // 4b. Seed two ALERT Hospital doctors with weekly schedules (idempotent).
    const alertFacilityId = facilityIds.get('ALERT Hospital')!;
    const alertDeptRes = await client.query<{
      department_id: string;
      name: string;
    }>(
      `SELECT department_id, name FROM departments WHERE facility_id = $1`,
      [alertFacilityId]
    );
    const alertDept = (name: string) =>
      alertDeptRes.rows.find((row) => row.name === name)?.department_id!;
    const specRes = await client.query<{
      specialization_id: string;
      name_en: string;
    }>(`SELECT specialization_id, name_en FROM specializations`);
    const specId = (nameEn: string) =>
      specRes.rows.find((row) => row.name_en === nameEn)?.specialization_id!;

    const alertDoctors = [
      {
        email: 'hanna.bekele@mediconnect.et',
        phone: '+251911000101',
        fullName: 'Dr. Hanna Bekele',
        qualification: 'MD, Dermatologist',
        license: 'ET-MD-9002',
        fee: 400,
        years: 10,
        bio: 'Dermatologist with 10 years of experience in skin, hair, and nail conditions.',
        photo: '/uploads/avatars/doctors/hanna-bekele.jpg',
        department: 'Dermatology',
        specialization: 'Dermatology',
        start: '09:00',
        end: '17:00',
        breakStart: '12:00',
        breakEnd: '13:00',
      },
      {
        email: 'dawit.alemu@mediconnect.et',
        phone: '+251911000102',
        fullName: 'Dr. Dawit Alemu',
        qualification: 'MD, Rehabilitation Medicine',
        license: 'ET-MD-9003',
        fee: 350,
        years: 6,
        bio: 'Rehabilitation physician focused on physical recovery and long-term care.',
        photo: '/uploads/avatars/doctors/dawit-alemu.jpg',
        department: 'Rehabilitation',
        specialization: 'General Practice',
        start: '08:30',
        end: '16:30',
        breakStart: '12:30',
        breakEnd: '13:30',
      },
    ];

    for (const doc of alertDoctors) {
      const existingUser = await client.query<{ user_id: string }>(
        `SELECT user_id FROM users WHERE email = $1`,
        [doc.email]
      );
      if (existingUser.rowCount && existingUser.rowCount > 0) {
        await client.query(
          `UPDATE doctors
           SET profile_picture_url = COALESCE(profile_picture_url, $2)
           WHERE user_id = $1`,
          [existingUser.rows[0].user_id, doc.photo]
        );
        continue;
      }
      const userRes = await client.query<{ user_id: string }>(
        `INSERT INTO users (phone_e164, email, password_hash, role, is_email_verified, is_phone_verified)
         VALUES ($1, $2, $3, 'DOCTOR', TRUE, TRUE)
         RETURNING user_id`,
        [doc.phone, doc.email, defaultPasswordHash]
      );
      const docRes = await client.query<{ doctor_id: string }>(
        `INSERT INTO doctors (
           user_id, facility_id, department_id, specialization_id,
           full_name, qualification, license_number, consultation_fee_etb,
           bio, spoken_languages, years_experience, profile_picture_url
         ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'English, Amharic', $10, $11)
         RETURNING doctor_id`,
        [
          userRes.rows[0].user_id,
          alertFacilityId,
          alertDept(doc.department),
          specId(doc.specialization),
          doc.fullName,
          doc.qualification,
          doc.license,
          doc.fee,
          doc.bio,
          doc.years,
          doc.photo,
        ]
      );
      for (const day of [1, 2, 3, 4, 5]) {
        await client.query(
          `INSERT INTO doctor_schedules (
            doctor_id, facility_id, day_of_week, start_time, end_time,
            break_start, break_end, slot_duration_min
          ) VALUES ($1, $2, $3, $4, $5, $6, $7, 30)`,
          [
            docRes.rows[0].doctor_id,
            alertFacilityId,
            day,
            doc.start,
            doc.end,
            doc.breakStart,
            doc.breakEnd,
          ]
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
