-- ============================================================
-- DEMO SEED DATA — Akun presentasi (1 user per role)
-- Password menggunakan format SHA-256 (legacy),
-- worker akan auto-migrate ke PBKDF2 saat login pertama.
-- ============================================================

INSERT OR IGNORE INTO users (id, username, full_name, email, password_hash, is_active) VALUES
  ('u1', 'admin',    'Super Admin',         'admin@sma.demo',     '240be518fabd2724ddb6f04eeb1da5967448d7e831c08c8fa822809f74c720a9', 1),
  ('u2', 'kepsek',   'Kepala Sekolah',      'kepsek@sma.demo',    '2da37a54c319f44b57f2f7fbf6b8feb854f60dcfa87d9671cf185e4dc19e9e07', 1),
  ('u3', 'wakakur',  'Wakil Kepala',        'wakakur@sma.demo',   '95897f14926e797aed40ef45e7b0ada63a76427f70631ffcc504cd2b0e55acb2', 1),
  ('u4', 'operator', 'Operator Data',       'operator@sma.demo',  'ec6e1c25258002eb1c67d15c7f45da7945fa4c58778fd7d88faa5e53e3b4698d', 1),
  ('u5', 'keuangan', 'Admin Keuangan',      'keuangan@sma.demo',  '08cafdcd382ab4240e3d73f0dfa657aef83f9a0bbbdc9371be8f8da245647447', 1),
  ('u6', 'guru',     'Guru Mapel',          'guru@sma.demo',      'ae81343369944399b70de862dbe75536faa8e44c50ad0a312e380303173f4756', 1),
  ('u7', 'bimbel',   'Guru Bimbingan',      'bimbel@sma.demo',    '5d0b9774ab4ea4fe020d563890ebac4a6c8dab3bc32e16839b9585bfa60d37ac', 1),
  ('u8', 'ortu',     'Orang Tua',           'ortu@sma.demo',      '82e3edf5f5f3a46b5f94579b61817fd9a1f356adcef5ee22da3b96ef775c4860', 1);

INSERT OR IGNORE INTO user_roles (user_id, role_id, is_primary) VALUES
  ('u1', 'r1', 1),  -- SA
  ('u2', 'r2', 1),  -- KS
  ('u3', 'r3', 1),  -- WK
  ('u4', 'r4', 1),  -- OP
  ('u5', 'r5', 1),  -- AK
  ('u6', 'r6', 1),  -- GM
  ('u7', 'r7', 1),  -- GB
  ('u8', 'r8', 1);  -- OT
