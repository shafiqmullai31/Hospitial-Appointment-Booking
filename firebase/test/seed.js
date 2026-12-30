// Seeds the LOCAL EMULATORS with Apollo/MIOT demo data. Never touches a real project.
// Usage (emulators running):  SEED_PASSWORD='choose-one' npm run seed
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const password = process.env.SEED_PASSWORD;
if (!password || password.length < 6) {
  console.error('Set SEED_PASSWORD (6+ characters).');
  process.exit(1);
}
initializeApp({ projectId: 'demo-hospital' });
const db = getFirestore();
const now = FieldValue.serverTimestamp();

async function user(uid, email, name, role, hospitalId = null, branches = []) {
  await getAuth().createUser({ uid, email, password }).catch((e) => {
    if (!String(e.code).includes('already-exists')) throw e;
  });
  await db.doc(`users/${uid}`).set({
    uid, email, name, role, hospitalId, assignedBranchIds: branches,
    phone: '9000000000', city: 'Chennai', isActive: true, createdAt: now, updatedAt: now,
  });
}

async function hospital(id, name, branchName, address) {
  await db.doc(`hospitals/${id}`).set({
    name, slug: id, logoUrl: '', description: `${name} (demo data)`, email: `info@${id}.test`,
    phone: '0440000000', address, city: 'Chennai', state: 'Tamil Nadu', country: 'India',
    isActive: true, autoConfirm: false, doctorsCanDecide: true, doctorsManageSchedule: true,
    cancelCutoffHours: 2, createdBy: 'super', createdAt: now, updatedAt: now,
  });
  const branchId = `${id}-main`;
  await db.doc(`branches/${branchId}`).set({
    hospitalId: id, name: branchName, branchCode: 'MAIN', address, city: 'Chennai', state: 'Tamil Nadu',
    country: 'India', phone: '0440000000', email: `main@${id}.test`, openingHours: '24 hours',
    utcOffsetMinutes: 330, isActive: true, createdAt: now, updatedAt: now,
  });
  await db.doc(`departments/${id}-cardio`).set({
    hospitalId: id, branchId, name: 'Cardiology', description: '', isActive: true, createdAt: now,
  });
  const doctorId = `${id}-doctor`;
  await user(doctorId, `doctor@${id}.test`, `Dr. ${name} Kumar`, 'doctor', id, [branchId]);
  await db.doc(`doctors/${doctorId}`).set({
    uid: doctorId, hospitalId: id, name: `Dr. ${name} Kumar`, qualification: 'MD', specialization: 'Cardiology',
    experience: 10, consultationFee: 500, branchIds: [branchId], departmentIds: [`${id}-cardio`],
    profileImageUrl: '', isActive: true, createdAt: now, updatedAt: now,
  });
  await db.doc(`schedules/${id}-schedule`).set({
    hospitalId: id, branchId, doctorId, dayKey: 0, weekdays: [1, 2, 3, 4, 5, 6, 7],
    startMinute: 540, endMinute: 720, slotDuration: 15, maxPatientsPerSlot: 1, isActive: true, createdAt: now,
  });
  await user(`${id}-admin`, `admin@${id}.test`, `${name} Admin`, 'hospitalAdmin', id);
}

(async () => {
  await user('super', 'superadmin@hospitals.com', 'App Support', 'superAdmin');
  await hospital('apollo', 'Apollo', 'Apollo Greams Road', 'Greams Road');
  await hospital('miot', 'MIOT', 'MIOT Chennai', 'Manapakkam');
  await user('patient1', 'patient@example.test', 'Demo Patient', 'patient');
  console.log('Seeded. Log in with any seeded e-mail and your SEED_PASSWORD.');
})().catch((e) => { console.error(e); process.exit(1); });
