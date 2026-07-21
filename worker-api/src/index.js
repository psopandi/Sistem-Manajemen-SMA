// ═══════════════════════════════════════════════════════════════
//   UTILITY FUNCTIONS
// ═══════════════════════════════════════════════════════════════

function getAllowedOrigin(env) {
  return env.ALLOWED_ORIGIN || "http://localhost:8080";
}

function corsResponse(data, status = 200, env = {}) {
  const origin = getAllowedOrigin(env);
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Access-Control-Allow-Origin": origin,
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, X-API-Key, Authorization",
      "Access-Control-Max-Age": "86400",
      "Vary": "Origin",
    },
  });
}

// ── PASSWORD HASHING: PBKDF2 + SHA-256 (100k iterations) ─────
// Format: "pbkdf2$iterations$salt$hash"
async function hashPassword(password) {
  const saltBytes = new Uint8Array(16);
  crypto.getRandomValues(saltBytes);
  const salt = Array.from(saltBytes).map(b => b.toString(16).padStart(2, '0')).join('');

  const encoder = new TextEncoder();
  const keyMaterial = await crypto.subtle.importKey(
    'raw', encoder.encode(password), 'PBKDF2', false, ['deriveBits']
  );
  const derivedBits = await crypto.subtle.deriveBits(
    { name: 'PBKDF2', salt: encoder.encode(salt), iterations: 100000, hash: 'SHA-256' },
    keyMaterial, 256
  );
  const hashArray = Array.from(new Uint8Array(derivedBits));
  const hash = hashArray.map(b => b.toString(16).padStart(2, '0')).join('');

  return `pbkdf2$100000$${salt}$${hash}`;
}

async function verifyPassword(password, stored) {
  // Legacy SHA-256 (tanpa salt) — untuk migrasi akun lama
  if (!stored.startsWith('pbkdf2$')) {
    const msgUint8 = new TextEncoder().encode(password);
    const hashBuffer = await crypto.subtle.digest('SHA-256', msgUint8);
    const hashArray = Array.from(new Uint8Array(hashBuffer));
    const hash = hashArray.map(b => b.toString(16).padStart(2, '0')).join('');
    return hash === stored;
  }

  // PBKDF2 format: pbkdf2$iterations$salt$hash
  const parts = stored.split('$');
  if (parts.length !== 4) return false;
  const iterations = parseInt(parts[1], 10);
  const salt = parts[2];
  const expectedHash = parts[3];

  const encoder = new TextEncoder();
  const keyMaterial = await crypto.subtle.importKey(
    'raw', encoder.encode(password), 'PBKDF2', false, ['deriveBits']
  );
  const derivedBits = await crypto.subtle.deriveBits(
    { name: 'PBKDF2', salt: encoder.encode(salt), iterations, hash: 'SHA-256' },
    keyMaterial, 256
  );
  const hashArray = Array.from(new Uint8Array(derivedBits));
  const hash = hashArray.map(b => b.toString(16).padStart(2, '0')).join('');

  return hash === expectedHash;
}

// ── JWT TOKEN ─────────────────────────────────────────────────
async function hmacSHA256(message, secret) {
  const encoder = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw', encoder.encode(secret), { name: 'HMAC', hash: 'SHA-256' },
    false, ['sign']
  );
  const signature = await crypto.subtle.sign('HMAC', key, encoder.encode(message));
  return btoa(String.fromCharCode(...new Uint8Array(signature)))
    .replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
}

function base64URLEncode(data) {
  return btoa(JSON.stringify(data)).replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
}

function base64URLDecode(str) {
  try {
    str = str.replace(/-/g, '+').replace(/_/g, '/');
    while (str.length % 4) str += '=';
    return JSON.parse(atob(str));
  } catch { return null; }
}

async function createJWT(payload, secret) {
  const header = { alg: 'HS256', typ: 'JWT' };
  const encodedHeader = base64URLEncode(header);
  const encodedPayload = base64URLEncode(payload);
  const signature = await hmacSHA256(`${encodedHeader}.${encodedPayload}`, secret);
  return `${encodedHeader}.${encodedPayload}.${signature}`;
}

async function verifyJWT(token, secret) {
  try {
    const parts = token.split('.');
    if (parts.length !== 3) return null;

    const signature = await hmacSHA256(`${parts[0]}.${parts[1]}`, secret);
    if (signature !== parts[2]) return null;

    const payload = base64URLDecode(parts[1]);
    if (!payload || (payload.exp && payload.exp < Math.floor(Date.now() / 1000))) {
      return null;
    }
    return payload;
  } catch { return null; }
}

function authenticateRequest(request, env) {
  const authHeader = request.headers.get('Authorization');
  if (!authHeader || !authHeader.startsWith('Bearer ')) return null;
  return verifyJWT(authHeader.slice(7), env.JWT_SECRET);
}

// ── AES-GCM ENCRYPTION ────────────────────────────────────────
async function getEncryptionKey(env) {
  const masterKey = env.ENCRYPTION_KEY || env.JWT_SECRET || env.API_KEY;
  const keyMaterial = await crypto.subtle.importKey(
    'raw', new TextEncoder().encode(masterKey.padEnd(32, 'X').slice(0, 32)),
    { name: 'AES-GCM' }, false, ['encrypt', 'decrypt']
  );
  return keyMaterial;
}

async function encryptData(plaintext, env) {
  const key = await getEncryptionKey(env);
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const encoded = new TextEncoder().encode(plaintext);
  const ciphertext = await crypto.subtle.encrypt(
    { name: 'AES-GCM', iv }, key, encoded
  );
  // Format: base64(iv) + '.' + base64(ciphertext)
  const ivB64 = btoa(String.fromCharCode(...iv));
  const ctB64 = btoa(String.fromCharCode(...new Uint8Array(ciphertext)));
  return `${ivB64}.${ctB64}`;
}

async function decryptData(encrypted, env) {
  const parts = encrypted.split('.');
  if (parts.length !== 2) return null;
  try {
    const iv = Uint8Array.from(atob(parts[0]), c => c.charCodeAt(0));
    const ct = Uint8Array.from(atob(parts[1]), c => c.charCodeAt(0));
    const key = await getEncryptionKey(env);
    const decrypted = await crypto.subtle.decrypt(
      { name: 'AES-GCM', iv }, key, ct
    );
    return new TextDecoder().decode(decrypted);
  } catch { return null; }
}

// ── ENCRYPT/DECRYPT HANDLERS ──────────────────────────────────
async function handleEncrypt(request, env) {
  const apiKey = request.headers.get('X-API-Key');
  if (env.API_KEY && apiKey !== env.API_KEY) {
    return corsResponse({ success: false, message: 'Unauthorized' }, 401, env);
  }
  try {
    const { data } = await request.json();
    if (!data) return corsResponse({ success: false, message: 'Data wajib ada' }, 400, env);
    const encrypted = await encryptData(data, env);
    return corsResponse({ success: true, encrypted }, 200, env);
  } catch (err) {
    return corsResponse({ success: false, message: 'Encrypt error: ' + err.message }, 500, env);
  }
}

async function handleDecrypt(request, env) {
  const apiKey = request.headers.get('X-API-Key');
  if (env.API_KEY && apiKey !== env.API_KEY) {
    return corsResponse({ success: false, message: 'Unauthorized' }, 401, env);
  }
  try {
    const { encrypted } = await request.json();
    if (!encrypted) return corsResponse({ success: false, message: 'Encrypted data wajib ada' }, 400, env);
    const data = await decryptData(encrypted, env);
    if (data === null) return corsResponse({ success: false, message: 'Gagal mendekripsi data' }, 400, env);
    return corsResponse({ success: true, data }, 200, env);
  } catch (err) {
    return corsResponse({ success: false, message: 'Decrypt error: ' + err.message }, 500, env);
  }
}

// ═══════════════════════════════════════════════════════════════
//   HANDLER: LOGIN
// ═══════════════════════════════════════════════════════════════
async function handleLogin(request, env) {
  try {
    const body = await request.json();
    const { identifier, password, deviceId, deviceName } = body;

    if (!identifier || !password) {
      return corsResponse({ success: false, message: "Username dan password wajib diisi" }, 400, env);
    }

    const userResult = await env.DB.prepare(`
      SELECT u.id, u.username, u.full_name, u.nis_nip, u.email, u.password_hash, u.is_active, u.profile_url
      FROM users u
      WHERE (u.username = ? OR u.email = ?)
      LIMIT 1
    `).bind(identifier, identifier).all();

    if (!userResult.results || userResult.results.length === 0) {
      return corsResponse({ success: false, message: "Username atau password salah" }, 401, env);
    }

    const user = userResult.results[0];

    if (user.is_active === 0) {
      return corsResponse({ success: false, message: "Akun nonaktif, hubungi administrator" }, 403, env);
    }

    // Verifikasi password (support legacy SHA-256 + new PBKDF2)
    const passwordValid = await verifyPassword(password, user.password_hash);
    if (!passwordValid) {
      return corsResponse({ success: false, message: "Username atau password salah" }, 401, env);
    }

    // Migrasi otomatis: jika masih pakai SHA-256 lama, rehash ke PBKDF2
    if (!user.password_hash.startsWith('pbkdf2$')) {
      const newHash = await hashPassword(password);
      await env.DB.prepare("UPDATE users SET password_hash = ? WHERE id = ?")
        .bind(newHash, user.id).run();
    }

    // Device session management
    if (deviceId) {
      await env.DB.prepare(`
        CREATE TABLE IF NOT EXISTS user_sessions (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id TEXT,
          device_id TEXT,
          device_name TEXT,
          last_active DATETIME DEFAULT CURRENT_TIMESTAMP,
          UNIQUE(user_id, device_id)
        )
      `).run();

      const existingSession = await env.DB.prepare(
        "SELECT id FROM user_sessions WHERE user_id = ? AND device_id = ?"
      ).bind(user.id, deviceId).all();

      if (!existingSession.results || existingSession.results.length === 0) {
        const sessionCount = await env.DB.prepare(
          "SELECT COUNT(*) as count FROM user_sessions WHERE user_id = ?"
        ).bind(user.id).all();

        if (sessionCount.results[0].count >= 2) {
          return corsResponse({
            success: false,
            message: "Batas maksimal 2 perangkat tercapai. Silakan logout dari perangkat lain."
          }, 403, env);
        }

        await env.DB.prepare(
          "INSERT INTO user_sessions (user_id, device_id, device_name) VALUES (?, ?, ?)"
        ).bind(user.id, deviceId, deviceName || "Unknown Device").run();
      } else {
        await env.DB.prepare(
          "UPDATE user_sessions SET last_active = CURRENT_TIMESTAMP WHERE user_id = ? AND device_id = ?"
        ).bind(user.id, deviceId).run();
      }
    }

    // Ambil roles
    const rolesResult = await env.DB.prepare(`
      SELECT r.code, r.nama, ur.is_primary
      FROM user_roles ur
      JOIN roles r ON ur.role_id = r.id
      WHERE ur.user_id = ?
      ORDER BY ur.is_primary DESC
    `).bind(user.id).all();

    const primaryRole = rolesResult.results?.find(r => r.is_primary === 1)
      || rolesResult.results?.[0];

    let isWaliKelas = false;
    if (primaryRole?.code === 'guru' || primaryRole?.code === 'GM' || primaryRole?.code === 'SA') {
      const teacherResult = await env.DB.prepare(
        "SELECT is_wali_kelas FROM teachers WHERE user_id = ? LIMIT 1"
      ).bind(user.id).all();
      isWaliKelas = teacherResult.results?.[0]?.is_wali_kelas === 1;
    }

    // Generate JWT token
    const jwtSecret = env.JWT_SECRET || env.API_KEY;
    const token = await createJWT({
      sub: user.id,
      username: user.username,
      role: primaryRole?.code || null,
      iat: Math.floor(Date.now() / 1000),
      exp: Math.floor(Date.now() / 1000) + (24 * 60 * 60), // 24 jam
    }, jwtSecret);

    return corsResponse({
      success: true,
      token: token,
      user: {
        id:            user.id,
        username:      user.username,
        full_name:     user.full_name || user.username,
        nis_nip:       user.nis_nip,
        email:         user.email,
        is_active:     user.is_active === 1,
        role_code:     primaryRole?.code  ?? null,
        role_name:     primaryRole?.nama  ?? null,
        is_wali_kelas: isWaliKelas,
        profile_url:   user.profile_url,
      },
    }, 200, env);

  } catch (err) {
    console.error("Login error:", err);
    return corsResponse({ success: false, message: "Server error: " + err.message }, 500, env);
  }
}

// ── HANDLER: VERIFY TOKEN ─────────────────────────────────────
async function handleVerifyToken(request, env) {
  const payload = await authenticateRequest(request, env);
  if (!payload) {
    return corsResponse({ success: false, message: "Token tidak valid atau kadaluarsa" }, 401, env);
  }
  return corsResponse({ success: true, user: payload }, 200, env);
}

// ── HANDLER: CHANGE PASSWORD ──────────────────────────────────
async function handleChangePassword(request, env) {
  const payload = await authenticateRequest(request, env);
  if (!payload) {
    return corsResponse({ success: false, message: "Unauthorized" }, 401, env);
  }

  try {
    const body = await request.json();
    const { oldPassword, newPassword } = body;

    if (!oldPassword || !newPassword) {
      return corsResponse({ success: false, message: "Password lama dan baru wajib diisi" }, 400, env);
    }
    if (newPassword.length < 6) {
      return corsResponse({ success: false, message: "Password minimal 6 karakter" }, 400, env);
    }

    const userResult = await env.DB.prepare(
      "SELECT password_hash FROM users WHERE id = ?"
    ).bind(payload.sub).all();

    if (!userResult.results || userResult.results.length === 0) {
      return corsResponse({ success: false, message: "User tidak ditemukan" }, 404, env);
    }

    const valid = await verifyPassword(oldPassword, userResult.results[0].password_hash);
    if (!valid) {
      return corsResponse({ success: false, message: "Password lama salah" }, 401, env);
    }

    const newHash = await hashPassword(newPassword);
    await env.DB.prepare("UPDATE users SET password_hash = ? WHERE id = ?")
      .bind(newHash, payload.sub).run();

    return corsResponse({ success: true, message: "Password berhasil diubah" }, 200, env);
  } catch (err) {
    return corsResponse({ success: false, message: "Error: " + err.message }, 500, env);
  }
}

// ═══════════════════════════════════════════════════════════════
//   RLS — ROW LEVEL SECURITY
// ═══════════════════════════════════════════════════════════════

// Ekstrak tipe operasi dan nama tabel dari SQL
function parseSqlOperation(sql) {
  const cleaned = sql.trim().replace(/\s+/g, ' ');

  let match;

  // SELECT ... FROM table
  match = cleaned.match(/^\s*SELECT\s+.+?\s+FROM\s+`?(\w+)`?/i);
  if (match) return { operation: 'SELECT', table: match[1].toLowerCase() };

  // INSERT INTO table
  match = cleaned.match(/^\s*INSERT\s+(?:OR\s+\w+\s+)?INTO\s+`?(\w+)`?/i);
  if (match) return { operation: 'INSERT', table: match[1].toLowerCase() };

  // UPDATE table SET
  match = cleaned.match(/^\s*UPDATE\s+`?(\w+)`?\s+SET/i);
  if (match) return { operation: 'UPDATE', table: match[1].toLowerCase() };

  // DELETE FROM table
  match = cleaned.match(/^\s*DELETE\s+FROM\s+`?(\w+)`?/i);
  if (match) return { operation: 'DELETE', table: match[1].toLowerCase() };

  // CREATE TABLE IF NOT EXISTS table
  match = cleaned.match(/^\s*CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?`?(\w+)`?/i);
  if (match) return { operation: 'CREATE', table: match[1].toLowerCase() };

  // ALTER TABLE table
  match = cleaned.match(/^\s*ALTER\s+TABLE\s+`?(\w+)`?/i);
  if (match) return { operation: 'ALTER', table: match[1].toLowerCase() };

  return { operation: 'UNKNOWN', table: null };
}

// Cek apakah role diizinkan melakukan operasi pada tabel
async function checkRlsAccess(env, role, table, operation) {
  // SA selalu diizinkan
  if (role === 'SA') return { allowed: true };

  // Mapping operasi ke kolom policy
  const opMap = {
    'SELECT': 'can_select',
    'INSERT': 'can_insert',
    'UPDATE': 'can_update',
    'DELETE': 'can_delete',
    'CREATE': 'can_insert',   // CREATE ≈ INSERT untuk policy
    'ALTER':  'can_update',   // ALTER ≈ UPDATE untuk policy
  };

  const col = opMap[operation];
  if (!col) return { allowed: false, reason: `Operasi ${operation} tidak dikenal` };

  try {
    const result = await env.DB.prepare(`
      SELECT ${col}, row_filter FROM rls_policies
      WHERE role_code = ? AND table_name = ?
      LIMIT 1
    `).bind(role, table).all();

    if (!result.results || result.results.length === 0) {
      return { allowed: false, reason: `Role ${role} tidak punya akses ke tabel ${table}` };
    }

    const policy = result.results[0];
    if (policy[col] !== 1) {
      return { allowed: false, reason: `Role ${role} tidak diizinkan ${operation} pada tabel ${table}` };
    }

    return { allowed: true, rowFilter: operation === 'SELECT' ? policy.row_filter : null };
  } catch (err) {
    // Jika tabel rls_policies belum ada, izinkan (untuk inisialisasi)
    if (err.message && err.message.includes('no such table')) {
      console.warn('RLS: tabel rls_policies belum ada, mengizinkan akses default');
      return { allowed: true };
    }
    console.error('RLS check error:', err);
    return { allowed: false, reason: 'RLS internal error' };
  }
}

// Terapkan row filter ke SQL SELECT
function applyRowFilter(sql, filter) {
  if (!filter) return sql;

  // Cari WHERE clause yang sudah ada
  const upperSql = sql.toUpperCase();
  const whereIdx = upperSql.indexOf(' WHERE ');
  const limitIdx = upperSql.indexOf(' LIMIT ');
  const orderIdx = upperSql.indexOf(' ORDER BY ');
  const groupIdx = upperSql.indexOf(' GROUP BY ');

  // Tentukan posisi untuk menyisipkan filter
  let insertPos = sql.length;
  let suffix = '';

  if (groupIdx >= 0) {
    insertPos = groupIdx;
    suffix = sql.slice(groupIdx);
  } else if (orderIdx >= 0) {
    insertPos = orderIdx;
    suffix = sql.slice(orderIdx);
  } else if (limitIdx >= 0) {
    insertPos = limitIdx;
    suffix = sql.slice(limitIdx);
  }

  if (whereIdx >= 0 && whereIdx < insertPos) {
    // Ada WHERE clause, tambahkan AND
    return sql.slice(0, insertPos) + ` AND ${filter}` + suffix;
  } else {
    // Tidak ada WHERE, tambahkan WHERE
    return sql.slice(0, insertPos) + ` WHERE ${filter}` + suffix;
  }
}

// Audit log
async function auditLog(env, userId, action, tableName, recordId, description, oldValues, newValues) {
  try {
    const id = 'aud_' + Date.now() + '_' + Math.random().toString(36).slice(2, 8);
    await env.DB.prepare(`
      INSERT INTO audit_logs (id, user_id, action, table_name, record_id, description, old_values, new_values)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?)
    `).bind(id, userId || 'system', action, tableName, recordId || null,
      description || null, oldValues ? JSON.stringify(oldValues) : null,
      newValues ? JSON.stringify(newValues) : null).run();
  } catch (err) {
    console.error('Audit log error:', err);
  }
}

// Inisialisasi tabel RLS policies dan data default
async function ensureRlsTable(env) {
  try {
    // Cek apakah tabel sudah ada
    const check = await env.DB.prepare(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='rls_policies'"
    ).all();

    if (check.results && check.results.length > 0) return; // sudah ada

    // Buat tabel
    await env.DB.prepare(`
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
      )
    `).run();

    // Seed default policies (39 tabel x 8 role = 312 baris)
    const defaultPolicies = [
      // SA — full akses semua tabel
      ...['users','roles','teachers','students','classes','subjects','academic_years','time_slots',
         'teaching_schedules','student_grades','reports','attendance','announcements','system_settings',
         'departments','semesters','ekskul','ekskul_participants','bimbel_programs','bimbel_participants',
         'bimbel_sessions','bimbel_progress','bimbel_materi','exam_schedules','pembayaran_spp',
         'biaya_lainnya','pengeluaran_operasional','tabungan','parent_students','audit_logs',
          'rls_policies','user_sessions','workflow_instances','workflow_actions',
          'user_roles'].map(t => ({
        role: 'SA', table: t, sel: 1, ins: 1, upd: 1, del: 1, desc: 'Super Admin: full akses'
      })),

      // KS — Kepala Sekolah (read mostly + announcements)
      ...['students','teachers','classes','subjects','teaching_schedules','student_grades',
         'reports','attendance','exam_schedules','departments','semesters','ekskul',
          'bimbel_programs','academic_years','time_slots'].map(t => ({
        role: 'KS', table: t, sel: 1, ins: 0, upd: 0, del: 0, desc: 'KS: baca'
      })),
      { role: 'KS', table: 'announcements', sel: 1, ins: 1, upd: 1, del: 0, desc: 'KS: kelola pengumuman' },

      // OP — Operator (CRUD master data)
      ...['students','teachers','classes','subjects','departments','academic_years',
          'ekskul','ekskul_participants','time_slots','announcements'].map(t => ({
        role: 'OP', table: t, sel: 1, ins: 1, upd: 1, del: 1, desc: 'OP: CRUD'
      })),
      { role: 'OP', table: 'users', sel: 1, ins: 0, upd: 1, del: 0, desc: 'OP: baca & edit user' },
      { role: 'OP', table: 'user_roles', sel: 1, ins: 0, upd: 0, del: 0, desc: 'OP: baca role' },

      // WK — Wakakur (akademik)
      ...['students','teachers','classes','subjects','student_grades','attendance',
          'departments','semesters','ekskul','ekskul_participants',
         'academic_years','time_slots','workflow_instances','workflow_actions'].map(t => ({
        role: 'WK', table: t, sel: 1, ins: 0, upd: 0, del: 0, desc: 'WK: baca'
      })),
      { role: 'WK', table: 'teaching_schedules', sel: 1, ins: 1, upd: 1, del: 1, desc: 'WK: CRUD jadwal' },
      { role: 'WK', table: 'reports', sel: 1, ins: 1, upd: 1, del: 0, desc: 'WK: generate & validasi' },
      { role: 'WK', table: 'exam_schedules', sel: 1, ins: 1, upd: 1, del: 1, desc: 'WK: CRUD jadwal ujian' },

      // AK — Admin Keuangan
      ...['students','pembayaran_spp','biaya_lainnya','pengeluaran_operasional','tabungan'].map(t => ({
        role: 'AK', table: t, sel: 1, ins: 1, upd: 1, del: 1, desc: 'AK: CRUD'
      })),

      // GM — Guru Mapel
      ...['students','subjects','teaching_schedules','exam_schedules','announcements'].map(t => ({
        role: 'GM', table: t, sel: 1, ins: 0, upd: 0, del: 0, desc: 'GM: baca'
      })),
      { role: 'GM', table: 'student_grades', sel: 1, ins: 1, upd: 1, del: 0, desc: 'GM: input nilai' },
      { role: 'GM', table: 'attendance', sel: 1, ins: 1, upd: 1, del: 0, desc: 'GM: input absensi' },

      // GB — Guru BK/Bimbel
      ...['students','announcements'].map(t => ({
        role: 'GB', table: t, sel: 1, ins: 0, upd: 0, del: 0, desc: 'GB: baca'
      })),
      ...['bimbel_programs','bimbel_participants','bimbel_sessions','bimbel_materi'].map(t => ({
        role: 'GB', table: t, sel: 1, ins: 1, upd: 1, del: 1, desc: 'GB: CRUD'
      })),
      { role: 'GB', table: 'bimbel_progress', sel: 1, ins: 1, upd: 1, del: 0, desc: 'GB: kelola progress' },

      // OT — Orang Tua (baca data anak)
      ...['students','student_grades','reports','attendance','pembayaran_spp',
         'biaya_lainnya','tabungan','exam_schedules','teaching_schedules','announcements'].map(t => ({
        role: 'OT', table: t, sel: 1, ins: 0, upd: 0, del: 0, desc: 'OT: baca'
      })),
    ];

    // Batch insert
    for (const p of defaultPolicies) {
      await env.DB.prepare(`
        INSERT OR IGNORE INTO rls_policies (role_code, table_name, can_select, can_insert, can_update, can_delete, description)
        VALUES (?, ?, ?, ?, ?, ?, ?)
      `).bind(p.role, p.table, p.sel, p.ins, p.upd, p.del, p.desc).run();
    }

    console.log('RLS: tabel & seed policies berhasil dibuat');
  } catch (err) {
    console.error('RLS init error:', err);
  }
}

// ═══════════════════════════════════════════════════════════════
//   HANDLER: QUERY (dengan RLS enforcement)
// ═══════════════════════════════════════════════════════════════
async function handleQuery(request, env) {
  // Cek API Key header (bypass RLS — untuk operasi sistem)
  const apiKey = request.headers.get("X-API-Key");
  let authPayload = null;
  let isApiKeyAuth = false;

  if (env.API_KEY && apiKey === env.API_KEY) {
    isApiKeyAuth = true;
  } else {
    // Coba autentikasi via JWT
    authPayload = await authenticateRequest(request, env);
    if (!authPayload) {
      return corsResponse({ success: false, message: "Unauthorized: API Key atau JWT token diperlukan" }, 401, env);
    }
  }

  try {
    const body = await request.json();
    const { sql, params } = body;

    if (!sql) {
      return corsResponse({ success: false, message: "Field sql wajib ada" }, 400, env);
    }

    // Block SQL berbahaya
    const sqlUpper = sql.trim().toUpperCase();
    const blocked = ["DROP TABLE", "DROP DATABASE", "TRUNCATE", "ATTACH DATABASE", "PRAGMA"];
    for (const b of blocked) {
      if (sqlUpper.includes(b)) {
        return corsResponse({ success: false, message: "Perintah SQL tidak diizinkan" }, 403, env);
      }
    }

    // Parse operasi dan tabel dari SQL
    const { operation, table } = parseSqlOperation(sql);

    // RLS enforcement (skip untuk operasi RLS itu sendiri)
    if (!isApiKeyAuth && table && !table.startsWith('rls_')) {
      const rls = await checkRlsAccess(env, authPayload.role, table, operation);
      if (!rls.allowed) {
        await auditLog(env, authPayload.sub, 'DENIED', table, null,
          `RLS: ${rls.reason}`);
        return corsResponse({
          success: false, message: `Akses ditolak: ${rls.reason}`,
          code: 'RLS_DENIED'
        }, 403, env);
      }

      // Terapkan row filter untuk SELECT
      let finalSql = sql;
      if (operation === 'SELECT' && rls.rowFilter) {
        finalSql = applyRowFilter(sql, rls.rowFilter);
      }

      // Eksekusi query
      const result = await env.DB.prepare(finalSql).bind(...(params || [])).all();

      // Audit log untuk operasi non-SELECT
      if (operation !== 'SELECT') {
        await auditLog(env, authPayload.sub, operation, table, null,
          `Query: ${sql.slice(0, 200)}`);
      }

      return corsResponse({ results: result.results || [], success: true }, 200, env);
    } else {
      // API Key auth atau tabel rls_* — tanpa RLS
      const result = await env.DB.prepare(sql).bind(...(params || [])).all();

      if (operation !== 'SELECT' && !isApiKeyAuth) {
        await auditLog(env, authPayload?.sub || 'system', operation, table || 'unknown', null,
          `Bypass RLS: ${sql.slice(0, 200)}`);
      }

      return corsResponse({ results: result.results || [], success: true }, 200, env);
    }
  } catch (err) {
    console.error("Query error:", err);
    return corsResponse({ success: false, message: "Query error: " + err.message }, 500, env);
  }
}

// ── HANDLER: RLS POLICY MANAGEMENT ────────────────────────────
async function handleRlsPolicies(request, env) {
  const payload = await authenticateRequest(request, env);
  if (!payload || payload.role !== 'SA') {
    return corsResponse({ success: false, message: "Hanya Super Admin" }, 403, env);
  }

  try {
    const result = await env.DB.prepare(`
      SELECT rp.*, r.nama as role_name
      FROM rls_policies rp
      LEFT JOIN roles r ON rp.role_code = r.code
      ORDER BY rp.role_code, rp.table_name
    `).all();

    return corsResponse({ success: true, policies: result.results || [] }, 200, env);
  } catch (err) {
    return corsResponse({ success: false, message: err.message }, 500, env);
  }
}

async function handleRlsUpdate(request, env) {
  const payload = await authenticateRequest(request, env);
  if (!payload || payload.role !== 'SA') {
    return corsResponse({ success: false, message: "Hanya Super Admin" }, 403, env);
  }

  try {
    const body = await request.json();
    const { id, can_select, can_insert, can_update, can_delete, row_filter } = body;

    const result = await env.DB.prepare(`
      UPDATE rls_policies
      SET can_select = ?, can_insert = ?, can_update = ?, can_delete = ?, row_filter = ?
      WHERE id = ?
    `).bind(can_select ? 1 : 0, can_insert ? 1 : 0, can_update ? 1 : 0, can_delete ? 1 : 0,
      row_filter || null, id).run();

    await auditLog(env, payload.sub, 'UPDATE', 'rls_policies', String(id),
      `Update policy #${id}`);

    return corsResponse({ success: true }, 200, env);
  } catch (err) {
    return corsResponse({ success: false, message: err.message }, 500, env);
  }
}

async function handleRlsReset(request, env) {
  const payload = await authenticateRequest(request, env);
  if (!payload || payload.role !== 'SA') {
    return corsResponse({ success: false, message: "Hanya Super Admin" }, 403, env);
  }

  try {
    await env.DB.prepare("DROP TABLE IF EXISTS rls_policies").run();
    await ensureRlsTable(env);

    await auditLog(env, payload.sub, 'RESET', 'rls_policies', null,
      'Reset semua RLS policies');

    return corsResponse({ success: true, message: "RLS policies berhasil direset" }, 200, env);
  } catch (err) {
    return corsResponse({ success: false, message: err.message }, 500, env);
  }
}

// ═══════════════════════════════════════════════════════════════
//   HANDLER: BACKUP (API Key only — operasi sensitif)
// ═══════════════════════════════════════════════════════════════
async function handleBackup(request, env) {
  const apiKey = request.headers.get("X-API-Key") || 
    new URL(request.url).searchParams.get("api_key");

  if (env.API_KEY && apiKey !== env.API_KEY) {
    return corsResponse({ success: false, message: "Unauthorized" }, 401, env);
  }

  try {
    const dump = await env.DB.dump();
    const origin = getAllowedOrigin(env);
    return new Response(dump, {
      status: 200,
      headers: {
        "Content-Type": "application/x-sqlite3",
        "Content-Disposition": `attachment; filename="backup_${Date.now()}.sqlite"`,
        "Access-Control-Allow-Origin": origin,
        "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type, X-API-Key",
        "Vary": "Origin",
      },
    });
  } catch (err) {
    return corsResponse({ success: false, message: "Backup error: " + err.message }, 500, env);
  }
}

// ═══════════════════════════════════════════════════════════════
//   HANDLER: UPLOAD (API Key only)
// ═══════════════════════════════════════════════════════════════
async function handleUpload(request, env) {
  const apiKey = request.headers.get("X-API-Key");
  if (env.API_KEY && apiKey !== env.API_KEY) {
    return corsResponse({ success: false, message: "Unauthorized" }, 401, env);
  }

  try {
    const formData = await request.formData();
    const file = formData.get("file");

    if (!file) {
      return corsResponse({ success: false, message: "File tidak ditemukan dalam request" }, 400, env);
    }

    const fileName = `${Date.now()}_${file.name.replace(/\s+/g, '_')}`;
    await env.STORAGE.put(fileName, await file.arrayBuffer(), {
      httpMetadata: { contentType: file.type },
    });

    return corsResponse({
      success: true,
      fileKey: fileName,
      fileName: file.name,
      fileUrl: `${new URL(request.url).origin}/file/${fileName}`
    }, 200, env);
  } catch (err) {
    return corsResponse({ success: false, message: "Upload error: " + err.message }, 500, env);
  }
}

// ═══════════════════════════════════════════════════════════════
//   HANDLER: GET FILE (R2 PROXY)
// ═══════════════════════════════════════════════════════════════
async function handleGetFile(request, env) {
  const url = new URL(request.url);
  const key = url.pathname.split("/file/")[1];

  if (!key) return corsResponse({ success: false, message: "Key missing" }, 400, env);

  const object = await env.STORAGE.get(key);

  if (object === null) {
    return corsResponse({ success: false, message: "File tidak ditemukan" }, 404, env);
  }

  const headers = new Headers();
  object.writeHttpMetadata(headers);
  const origin = getAllowedOrigin(env);
  headers.set("Access-Control-Allow-Origin", origin);
  headers.set("etag", object.httpEtag);
  headers.set("Cache-Control", "public, max-age=31536000");
  headers.set("Vary", "Origin");

  return new Response(object.body, { headers });
}

// Variabel module-level untuk RLS init (persisten per isolate Worker)
let rlsInitialized = false;

// ═══════════════════════════════════════════════════════════════
//   MAIN FETCH HANDLER
// ═══════════════════════════════════════════════════════════════
export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const origin = getAllowedOrigin(env);

    if (request.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: {
          "Access-Control-Allow-Origin": origin,
          "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
          "Access-Control-Allow-Headers": "Content-Type, X-API-Key, Authorization",
          "Access-Control-Max-Age": "86400",
          "Vary": "Origin",
        },
      });
    }

    // Inisialisasi RLS table (hanya sekali per isolate)
    if (!rlsInitialized) {
      await ensureRlsTable(env);
      rlsInitialized = true;
    }

    if (url.pathname === "/login")           return await handleLogin(request, env);
    if (url.pathname === "/verify-token")    return await handleVerifyToken(request, env);
    if (url.pathname === "/change-password") return await handleChangePassword(request, env);
    if (url.pathname === "/encrypt")         return await handleEncrypt(request, env);
    if (url.pathname === "/decrypt")         return await handleDecrypt(request, env);
    if (url.pathname === "/query")           return await handleQuery(request, env);
    if (url.pathname === "/upload")          return await handleUpload(request, env);
    if (url.pathname.startsWith("/file/"))   return await handleGetFile(request, env);
    if (url.pathname === "/backup")          return await handleBackup(request, env);
    if (url.pathname === "/rls/policies")    return await handleRlsPolicies(request, env);
    if (url.pathname === "/rls/update")      return await handleRlsUpdate(request, env);
    if (url.pathname === "/rls/reset")       return await handleRlsReset(request, env);
    if (url.pathname === "/health")          return corsResponse({ status: "ok", db: !!env.DB, storage: !!env.STORAGE }, 200, env);

    return corsResponse({ success: false, message: "Not Found" }, 404, env);
  },
};
