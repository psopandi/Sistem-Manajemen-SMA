-- SCHEMA LENGKAP SISTEM INFORMASI SMA (CLOUDFLARE D1 / SQLITE)
-- Versi: 2.0 (Migrated from Supabase)

-- 1. Tabel Users
CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    username TEXT UNIQUE NOT NULL,
    full_name TEXT,
    nis_nip TEXT,
    email TEXT UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    is_active INTEGER DEFAULT 1,
    profile_url TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 2. Tabel Roles
CREATE TABLE IF NOT EXISTS roles (
    id TEXT PRIMARY KEY,
    code TEXT UNIQUE NOT NULL, -- SA, KS, WK, OP, AK, GM, GB, OT, ST
    nama TEXT NOT NULL
);

-- 3. Tabel User Roles (Link User ke Role)
CREATE TABLE IF NOT EXISTS user_roles (
    user_id TEXT,
    role_id TEXT,
    is_primary INTEGER DEFAULT 0,
    PRIMARY KEY (user_id, role_id),
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (role_id) REFERENCES roles(id) ON DELETE CASCADE
);

-- 4. Tabel Teachers (Guru)
CREATE TABLE IF NOT EXISTS teachers (
    id TEXT PRIMARY KEY,
    user_id TEXT UNIQUE,
    nip TEXT UNIQUE,
    name TEXT NOT NULL,
    is_wali_kelas INTEGER DEFAULT 0,
    is_active INTEGER DEFAULT 1,
    FOREIGN KEY (user_id) REFERENCES users(id)
);

-- 5. Tabel Classes (Kelas)
CREATE TABLE IF NOT EXISTS classes (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    teacher_id TEXT, -- Wali Kelas
    FOREIGN KEY (teacher_id) REFERENCES teachers(id)
);

-- 6. Tabel Students (Siswa)
CREATE TABLE IF NOT EXISTS students (
    id TEXT PRIMARY KEY,
    user_id TEXT UNIQUE,
    nis TEXT UNIQUE,
    name TEXT NOT NULL,
    class_id TEXT,
    is_active INTEGER DEFAULT 1,
    status TEXT DEFAULT 'active',
    FOREIGN KEY (user_id) REFERENCES users(id),
    FOREIGN KEY (class_id) REFERENCES classes(id)
);

-- 7. Tabel Subjects (Mata Pelajaran)
CREATE TABLE IF NOT EXISTS subjects (
    id TEXT PRIMARY KEY,
    code TEXT UNIQUE,
    name TEXT NOT NULL,
    min_score REAL DEFAULT 75.0
);

-- 8. Tabel Academic Years (Tahun Ajaran)
CREATE TABLE IF NOT EXISTS academic_years (
    id TEXT PRIMARY KEY,
    year_name TEXT NOT NULL, -- Contoh: 2023/2024
    semester TEXT NOT NULL,  -- Ganjil / Genap
    is_active INTEGER DEFAULT 0
);

-- 9. Tabel Time Slots (Slot Waktu Jadwal)
CREATE TABLE IF NOT EXISTS time_slots (
    id TEXT PRIMARY KEY,
    day TEXT NOT NULL, -- Senin, Selasa, dst
    start_time TEXT NOT NULL,
    end_time TEXT NOT NULL
);

-- 10. Tabel Teaching Schedules (Jadwal Pelajaran)
CREATE TABLE IF NOT EXISTS teaching_schedules (
    id TEXT PRIMARY KEY,
    academic_year_id TEXT,
    class_id TEXT,
    subject_id TEXT,
    teacher_id TEXT,
    time_slot_id TEXT,
    UNIQUE(academic_year_id, class_id, time_slot_id),
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id),
    FOREIGN KEY (class_id) REFERENCES classes(id),
    FOREIGN KEY (subject_id) REFERENCES subjects(id),
    FOREIGN KEY (teacher_id) REFERENCES teachers(id),
    FOREIGN KEY (time_slot_id) REFERENCES time_slots(id)
);

-- 11. Tabel Student Grades (Nilai)
CREATE TABLE IF NOT EXISTS student_grades (
    id TEXT PRIMARY KEY,
    student_id TEXT,
    subject_id TEXT,
    semester_id TEXT,
    score REAL CHECK (score >= 0 AND score <= 100),
    type TEXT CHECK (type IN ('UTS', 'UAS', 'PAS', 'FINAL', 'HARIAN')),
    status TEXT DEFAULT 'draft',
    submitted_at DATETIME,
    submitted_by TEXT,
    workflow_id TEXT,
    UNIQUE(student_id, subject_id, semester_id, type),
    FOREIGN KEY (student_id) REFERENCES students(id),
    FOREIGN KEY (subject_id) REFERENCES subjects(id),
    FOREIGN KEY (semester_id) REFERENCES academic_years(id)
);

-- 12. Tabel Reports (Rapor)
CREATE TABLE IF NOT EXISTS reports (
    id TEXT PRIMARY KEY,
    student_id TEXT NOT NULL,
    semester_id TEXT NOT NULL,
    class_id TEXT NOT NULL,
    subject_scores JSON NOT NULL,
    final_score REAL,
    status TEXT DEFAULT 'draft',
    generated_by TEXT,
    validated_by TEXT,
    generated_at DATETIME,
    validated_at DATETIME,
    signed_by_ks TEXT,
    signed_at DATETIME,
    FOREIGN KEY (student_id) REFERENCES students(id),
    FOREIGN KEY (semester_id) REFERENCES semesters(id),
    FOREIGN KEY (class_id) REFERENCES classes(id)
);

-- 12b. Tabel Workflow Instances
CREATE TABLE IF NOT EXISTS workflow_instances (
    id TEXT PRIMARY KEY,
    entity_type TEXT NOT NULL,       -- 'grade', 'report', 'promotion'
    entity_id TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending',  -- pending, approved, rejected
    requested_by TEXT,
    requested_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    reviewed_by TEXT,
    reviewed_at DATETIME,
    notes TEXT,
    FOREIGN KEY (requested_by) REFERENCES users(id),
    FOREIGN KEY (reviewed_by) REFERENCES users(id)
);

-- 12c. Tabel Workflow Actions (Audit Trail)
CREATE TABLE IF NOT EXISTS workflow_actions (
    id TEXT PRIMARY KEY,
    workflow_id TEXT NOT NULL,
    action TEXT NOT NULL,             -- submit, approve, reject, revise
    actor_id TEXT NOT NULL,
    notes TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (workflow_id) REFERENCES workflow_instances(id),
    FOREIGN KEY (actor_id) REFERENCES users(id)
);

-- 13. Tabel Attendance (Absensi)
CREATE TABLE IF NOT EXISTS attendance (
    id TEXT PRIMARY KEY,
    student_id TEXT,
    class_id TEXT,
    teacher_id TEXT,
    date TEXT,
    status TEXT CHECK (status IN ('hadir', 'izin', 'sakit', 'alpha')),
    notes TEXT,
    UNIQUE(student_id, date),
    FOREIGN KEY (student_id) REFERENCES students(id)
);

-- 13. Tabel Announcements (Pengumuman)
CREATE TABLE IF NOT EXISTS announcements (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    content TEXT NOT NULL,
    target_role TEXT DEFAULT 'all',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 14. Tabel System Settings
CREATE TABLE IF NOT EXISTS system_settings (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    school_name TEXT NOT NULL DEFAULT 'SI SMA',
    headmaster_name TEXT NOT NULL DEFAULT 'H. Ahmad Syaifuddin, M.Pd',
    logo_url TEXT,
    favicon_url TEXT,
    guru_ai_keys TEXT DEFAULT '[]',
    guru_ai_engine TEXT DEFAULT 'OpenAI (GPT-4o)',
    belajar_ai_keys TEXT DEFAULT '[]',
    belajar_ai_engine TEXT DEFAULT 'Gemini (1.5 Pro)',
    is_maintenance INTEGER DEFAULT 0,
    gdrive_api_key TEXT,
    gdrive_folder_id TEXT,
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 15. Tabel Departments (Jurusan)
CREATE TABLE IF NOT EXISTS departments (
    id TEXT PRIMARY KEY,
    kode TEXT UNIQUE,
    nama TEXT NOT NULL
);

-- 16. Tabel Semesters
CREATE TABLE IF NOT EXISTS semesters (
    id TEXT PRIMARY KEY,
    tahun_ajaran_id TEXT,
    nama TEXT NOT NULL, -- Ganjil / Genap
    is_active INTEGER DEFAULT 0,
    kkm_default REAL DEFAULT 75.0,
    is_validated INTEGER DEFAULT 0,
    validated_by TEXT,
    FOREIGN KEY (tahun_ajaran_id) REFERENCES academic_years(id)
);

-- 17. Tabel Ekskul
CREATE TABLE IF NOT EXISTS ekskul (
    id TEXT PRIMARY KEY,
    nama TEXT NOT NULL,
    pembina TEXT
);

-- 18. Tabel Ekskul Participants
CREATE TABLE IF NOT EXISTS ekskul_participants (
    id TEXT PRIMARY KEY,
    ekskul_id TEXT,
    siswa_id TEXT,
    FOREIGN KEY (ekskul_id) REFERENCES ekskul(id),
    FOREIGN KEY (siswa_id) REFERENCES students(id)
);

-- 19. Tabel Bimbel Programs
CREATE TABLE IF NOT EXISTS bimbel_programs (
    id TEXT PRIMARY KEY,
    nama TEXT NOT NULL,
    guru_id TEXT,
    FOREIGN KEY (guru_id) REFERENCES teachers(id)
);

-- 20. Tabel Bimbel Participants
CREATE TABLE IF NOT EXISTS bimbel_participants (
    id TEXT PRIMARY KEY,
    program_id TEXT,
    siswa_id TEXT,
    status TEXT DEFAULT 'active',
    FOREIGN KEY (program_id) REFERENCES bimbel_programs(id),
    FOREIGN KEY (siswa_id) REFERENCES students(id)
);

-- 21. Tabel Bimbel Sessions
CREATE TABLE IF NOT EXISTS bimbel_sessions (
    id TEXT PRIMARY KEY,
    program_id TEXT,
    teacher_id TEXT,
    topic TEXT,
    session_date TEXT,
    duration_minutes INTEGER DEFAULT 60,
    FOREIGN KEY (program_id) REFERENCES bimbel_programs(id),
    FOREIGN KEY (teacher_id) REFERENCES teachers(id)
);

-- 22. Tabel Bimbel Progress (Nilai & Absensi per Sesi)
CREATE TABLE IF NOT EXISTS bimbel_progress (
    id TEXT PRIMARY KEY,
    session_id TEXT,
    student_id TEXT,
    is_present INTEGER DEFAULT 0,
    score REAL DEFAULT 0.0,
    notes TEXT,
    status TEXT DEFAULT 'draft',
    submitted_at DATETIME,
    submitted_by TEXT,
    approved_by TEXT,
    approved_at DATETIME,
    FOREIGN KEY (session_id) REFERENCES bimbel_sessions(id),
    FOREIGN KEY (student_id) REFERENCES students(id)
);

-- 23. Tabel Bimbel Materi
CREATE TABLE IF NOT EXISTS bimbel_materi (
    id TEXT PRIMARY KEY,
    program_id TEXT,
    type TEXT, -- PDF, Video, Link
    judul TEXT NOT NULL,
    url TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (program_id) REFERENCES bimbel_programs(id)
);

-- 24. Tabel Exam Schedules
CREATE TABLE IF NOT EXISTS exam_schedules (
    id TEXT PRIMARY KEY,
    exam_type TEXT,
    exam_name TEXT,
    semester TEXT,
    class_level TEXT,
    date_label TEXT,
    session_name TEXT,
    time_range TEXT,
    room_name TEXT,
    subject_name TEXT,
    supervisor_name TEXT,
    -- Grading service columns
    subject_id TEXT,
    class_id TEXT,
    semester_id TEXT,
    exam_date TEXT,
    start_time TEXT,
    end_time TEXT,
    room TEXT,
    type TEXT DEFAULT 'UAS',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (subject_id) REFERENCES subjects(id),
    FOREIGN KEY (class_id) REFERENCES classes(id),
    FOREIGN KEY (semester_id) REFERENCES academic_years(id)
);

-- 25. Tabel Pembayaran SPP
CREATE TABLE IF NOT EXISTS pembayaran_spp (
    id TEXT PRIMARY KEY,
    siswa_id TEXT,
    bulan TEXT,
    tahun TEXT,
    jumlah REAL,
    amount REAL DEFAULT 0,
    tanggal_bayar TEXT,
    status TEXT DEFAULT 'belum_bayar',
    needs_approval INTEGER DEFAULT 0,
    approved_by TEXT,
    approved_at DATETIME,
    FOREIGN KEY (siswa_id) REFERENCES students(id)
);

-- 25a. Tabel Payment Verifications (approval pembayaran besar)
CREATE TABLE IF NOT EXISTS payment_verifications (
    id TEXT PRIMARY KEY,
    payment_id TEXT NOT NULL,
    payment_type TEXT NOT NULL DEFAULT 'spp',
    amount REAL NOT NULL,
    status TEXT DEFAULT 'pending',
    requested_by TEXT,
    verified_by TEXT,
    verified_at DATETIME,
    notes TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (payment_id) REFERENCES pembayaran_spp(id)
);
CREATE INDEX IF NOT EXISTS idx_pv_status ON payment_verifications(status);
CREATE INDEX IF NOT EXISTS idx_pv_payment ON payment_verifications(payment_id);

-- 26. Tabel Biaya Lainnya
CREATE TABLE IF NOT EXISTS biaya_lainnya (
    id TEXT PRIMARY KEY,
    siswa_id TEXT,
    name TEXT,
    amount REAL,
    status TEXT DEFAULT 'belum_bayar',
    tenggat_waktu TEXT,
    FOREIGN KEY (siswa_id) REFERENCES students(id)
);

-- 27a. Tabel Pengeluaran Operasional
CREATE TABLE IF NOT EXISTS pengeluaran_operasional (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    amount REAL NOT NULL,
    tanggal TEXT DEFAULT CURRENT_TIMESTAMP,
    kategori TEXT,
    is_active INTEGER DEFAULT 1,
    FOREIGN KEY (kategori) REFERENCES biaya_lainnya(id)
);

-- 27b. Tabel Tabungan
CREATE TABLE IF NOT EXISTS tabungan (
    id TEXT PRIMARY KEY,
    siswa_id TEXT,
    jenis TEXT CHECK (jenis IN ('setor', 'tarik')),
    jumlah REAL,
    amount REAL DEFAULT 0,
    tanggal TEXT DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (siswa_id) REFERENCES students(id)
);

-- 28. Tabel Parent Students (Relasi Orang Tua ↔ Anak)
CREATE TABLE IF NOT EXISTS parent_students (
    id TEXT PRIMARY KEY,
    parent_user_id TEXT NOT NULL,
    student_id TEXT NOT NULL,
    relationship TEXT DEFAULT 'wali',
    FOREIGN KEY (parent_user_id) REFERENCES users(id),
    FOREIGN KEY (student_id) REFERENCES students(id),
    UNIQUE(parent_user_id, student_id)
);

-- 29. DATA AWAL (SEEDING) - ROLE
INSERT OR IGNORE INTO roles (id, code, nama) VALUES 
('r1', 'SA', 'Super Admin'),
('r2', 'KS', 'Kepala Sekolah'),
('r3', 'WK', 'Wakil Kepala'),
('r4', 'OP', 'Operator'),
('r5', 'AK', 'Admin Keuangan'),
('r6', 'GM', 'Guru Mapel'),
('r7', 'GB', 'Guru BK'),
('r8', 'OT', 'Orang Tua');

-- 25. Tabel Audit Logs
CREATE TABLE IF NOT EXISTS audit_logs (
    id TEXT PRIMARY KEY,
    user_id TEXT,
    action TEXT NOT NULL,           -- INSERT, UPDATE, DELETE
    table_name TEXT NOT NULL,
    record_id TEXT,
    description TEXT,
    old_values TEXT,                -- JSON
    new_values TEXT,                -- JSON
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id)
);
CREATE INDEX IF NOT EXISTS idx_audit_logs_table ON audit_logs(table_name, created_at);

-- 26a. Tabel Activity Logs (denormalized — untuk dashboard monitoring)
CREATE TABLE IF NOT EXISTS activity_logs (
    id TEXT PRIMARY KEY,
    user_id TEXT,
    user_name TEXT,
    role_code TEXT,
    action TEXT NOT NULL,
    domain TEXT NOT NULL,
    description TEXT,
    ip_address TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_activity_logs_role ON activity_logs(role_code, created_at);
CREATE INDEX IF NOT EXISTS idx_activity_logs_domain ON activity_logs(domain, created_at);
CREATE INDEX IF NOT EXISTS idx_activity_logs_created ON activity_logs(created_at);

-- 26. RLS POLICIES — Row-Level Security (diterapkan di Worker)
CREATE TABLE IF NOT EXISTS rls_policies (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    role_code TEXT NOT NULL,
    table_name TEXT NOT NULL,
    can_select INTEGER DEFAULT 0,
    can_insert INTEGER DEFAULT 0,
    can_update INTEGER DEFAULT 0,
    can_delete INTEGER DEFAULT 0,
    row_filter TEXT,
    description TEXT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(role_code, table_name)
);
CREATE INDEX IF NOT EXISTS idx_rls_role ON rls_policies(role_code);
CREATE INDEX IF NOT EXISTS idx_rls_table ON rls_policies(table_name);

-- Seed data RLS — SA punya akses penuh ke semua tabel
INSERT OR IGNORE INTO rls_policies (role_code, table_name, can_select, can_insert, can_update, can_delete, description) VALUES
('SA', 'users', 1,1,1,1, 'Super Admin: full akses'),
('SA', 'roles', 1,1,1,1, 'Super Admin: full akses'),
('SA', 'teachers', 1,1,1,1, 'Super Admin: full akses'),
('SA', 'students', 1,1,1,1, 'Super Admin: full akses'),
('SA', 'classes', 1,1,1,1, 'Super Admin: full akses'),
('SA', 'subjects', 1,1,1,1, 'Super Admin: full akses'),
-- ('SA', 'penilaian', 1,1,1,1, 'Super Admin: full akses'), -- ghost table, dihapus
('KS', 'students', 1,0,0,0, 'Kepala Sekolah: baca siswa'),
('KS', 'teachers', 1,0,0,0, 'Kepala Sekolah: baca guru'),
('KS', 'classes', 1,0,0,0, 'Kepala Sekolah: baca kelas'),
('KS', 'subjects', 1,0,0,0, 'Kepala Sekolah: baca mapel'),
('KS', 'teaching_schedules', 1,0,0,0, 'Kepala Sekolah: baca jadwal'),
('KS', 'student_grades', 1,0,0,0, 'Kepala Sekolah: baca nilai'),
('KS', 'reports', 1,0,0,0, 'Kepala Sekolah: baca rapor'),
('KS', 'announcements', 1,1,1,0, 'Kepala Sekolah: kelola pengumuman'),
('KS', 'attendance', 1,0,0,0, 'Kepala Sekolah: baca absensi'),
('KS', 'exam_schedules', 1,0,0,0, 'Kepala Sekolah: baca jadwal ujian'),
('WK', 'students', 1,0,0,0, 'Wakakur: baca siswa'),
('WK', 'teachers', 1,0,0,0, 'Wakakur: baca guru'),
('WK', 'classes', 1,0,0,0, 'Wakakur: baca kelas'),
('WK', 'subjects', 1,0,0,0, 'Wakakur: baca mapel'),
('WK', 'teaching_schedules', 1,1,1,1, 'Wakakur: kelola jadwal'),
('WK', 'student_grades', 1,0,0,0, 'Wakakur: baca nilai'),
('WK', 'reports', 1,0,1,0, 'Wakakur: generate & validasi rapor'),
('WK', 'attendance', 1,0,0,0, 'Wakakur: baca absensi'),
('WK', 'exam_schedules', 1,1,1,1, 'Wakakur: kelola jadwal ujian'),
('WK', 'semesters', 1,0,1,0, 'Wakakur: validasi semester'),
('OP', 'students', 1,1,1,1, 'Operator: CRUD siswa'),
('OP', 'teachers', 1,1,1,1, 'Operator: CRUD guru'),
('OP', 'classes', 1,1,1,1, 'Operator: CRUD kelas'),
('OP', 'subjects', 1,1,1,1, 'Operator: CRUD mapel'),
('OP', 'departments', 1,1,1,1, 'Operator: CRUD jurusan'),
('OP', 'academic_years', 1,1,1,1, 'Operator: CRUD tahun ajaran'),
('OP', 'ekskul', 1,1,1,1, 'Operator: CRUD ekskul'),
('OP', 'time_slots', 1,1,1,1, 'Operator: CRUD waktu'),
('AK', 'students', 1,0,0,0, 'Keuangan: baca siswa'),
('AK', 'pembayaran_spp', 1,1,1,1, 'Keuangan: CRUD SPP'),
('AK', 'biaya_lainnya', 1,1,1,1, 'Keuangan: CRUD biaya lain'),
('AK', 'pengeluaran_operasional', 1,1,1,1, 'Keuangan: CRUD pengeluaran'),
('AK', 'tabungan', 1,1,1,1, 'Keuangan: CRUD tabungan'),
('AK', 'payment_verifications', 1,1,1,1, 'Keuangan: CRUD verifikasi'),
('AK', 'audit_logs', 1,0,0,0, 'Keuangan: baca log'),
('AK', 'activity_logs', 1,0,0,0, 'Keuangan: baca log'),
('WK', 'pembayaran_spp', 1,0,0,0, 'Wakakur: lihat SPP'),
('WK', 'payment_verifications', 1,0,0,0, 'Wakakur: lihat verifikasi'),
('WK', 'activity_logs', 1,0,0,0, 'Wakakur: baca log'),
('GM', 'students', 1,0,0,0, 'Guru: baca siswa'),
('GM', 'subjects', 1,0,0,0, 'Guru: baca mapel'),
('GM', 'teaching_schedules', 1,0,0,0, 'Guru: baca jadwal'),
('GM', 'student_grades', 1,1,1,0, 'Guru: input & edit nilai'),
('GM', 'attendance', 1,1,1,0, 'Guru: input absensi'),
('GM', 'announcements', 1,0,0,0, 'Guru: baca pengumuman'),
('GM', 'exam_schedules', 1,0,0,0, 'Guru: baca jadwal ujian'),
('GB', 'students', 1,0,0,0, 'Guru BK: baca siswa'),
('GB', 'bimbel_programs', 1,1,1,1, 'Guru BK: kelola program bimbel'),
('GB', 'bimbel_participants', 1,1,1,1, 'Guru BK: kelola peserta'),
('GB', 'bimbel_sessions', 1,1,1,1, 'Guru BK: kelola sesi'),
('GB', 'bimbel_progress', 1,1,1,0, 'Guru BK: input progress'),
('WK', 'bimbel_progress', 1,0,1,0, 'Wakakur: approve progress bimbel'),
('WK', 'bimbel_programs', 1,0,0,0, 'Wakakur: lihat program bimbel'),
('WK', 'bimbel_sessions', 1,0,0,0, 'Wakakur: lihat sesi bimbel'),
('WK', 'bimbel_participants', 1,0,0,0, 'Wakakur: lihat peserta bimbel'),
('GB', 'bimbel_materi', 1,1,1,1, 'Guru BK: kelola materi'),
('GB', 'announcements', 1,0,0,0, 'Guru BK: baca pengumuman'),
('OT', 'students', 1,0,0,0, 'Orang Tua: baca anak'),
('OT', 'student_grades', 1,0,0,0, 'Orang Tua: baca nilai anak'),
('OT', 'reports', 1,0,0,0, 'Orang Tua: baca rapor anak'),
('OT', 'attendance', 1,0,0,0, 'Orang Tua: baca absensi anak'),
('OT', 'announcements', 1,0,0,0, 'Orang Tua: baca pengumuman'),
('OT', 'pembayaran_spp', 1,0,0,0, 'Orang Tua: baca tagihan'),
('OT', 'biaya_lainnya', 1,0,0,0, 'Orang Tua: baca biaya lain'),
('OT', 'exam_schedules', 1,0,0,0, 'Orang Tua: baca jadwal ujian'),
('OT', 'tabungan', 1,0,0,0, 'Orang Tua: baca tabungan'),
('OT', 'teaching_schedules', 1,0,0,0, 'Orang Tua: baca jadwal'),
('SA', 'audit_logs', 1,0,0,0, 'Super Admin: baca audit logs'),
('SA', 'activity_logs', 1,0,0,0, 'Super Admin: baca activity logs');

-- 27. DATA AWAL - SYSTEM SETTINGS
INSERT OR IGNORE INTO system_settings (id) VALUES (1);

-- NOTE: Akun default admin telah dihapus demi keamanan.
-- Buat akun Super Admin pertama melalui halaman register
-- atau jalankan migration SQL terpisah.
