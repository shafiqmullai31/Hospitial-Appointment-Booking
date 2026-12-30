const { test, before, after, beforeEach } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment, assertSucceeds, assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, getDocs, setDoc, updateDoc, deleteDoc, collection, query, where, writeBatch,
  Timestamp, serverTimestamp,
} = require('firebase/firestore');

let env;
const OFFSET = 330;
// Tomorrow, 09:00 branch time.
const t = new Date(Date.now() + OFFSET * 60000 + 86400000);
const dayKey = t.getUTCFullYear() * 10000 + (t.getUTCMonth() + 1) * 100 + t.getUTCDate();
const minute = 540;
const startAt = Timestamp.fromMillis(
  Date.UTC(t.getUTCFullYear(), t.getUTCMonth(), t.getUTCDate(), 0, minute - OFFSET));

const person = (role, hospitalId = null) => ({
  role, hospitalId, name: 'Name', email: 'x@y.test', phone: '9', city: '',
  assignedBranchIds: [], isActive: true,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-hospital',
    firestore: { rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8') },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const put = (p, d) => setDoc(doc(db, p), d);
    await put('users/super', person('superAdmin'));
    await put('users/apolloAdmin', person('hospitalAdmin', 'apollo'));
    await put('users/miotAdmin', person('hospitalAdmin', 'miot'));
    await put('users/drA', person('doctor', 'apollo'));
    await put('users/drM', person('doctor', 'miot'));
    await put('users/p1', person('patient'));
    await put('users/p2', person('patient'));
    for (const h of ['apollo', 'miot']) {
      await put(`hospitals/${h}`, { name: h, isActive: true, autoConfirm: false, doctorsCanDecide: true, cancelCutoffHours: 2, createdBy: 'super' });
      await put(`branches/${h}B`, { hospitalId: h, name: `${h}B`, isActive: true, utcOffsetMinutes: OFFSET });
    }
    await put('doctors/drA', { uid: 'drA', hospitalId: 'apollo', name: 'Dr A', branchIds: ['apolloB'], isActive: true });
    await put('schedules/s1', { hospitalId: 'apollo', branchId: 'apolloB', doctorId: 'drA', dayKey, weekdays: [], startMinute: 540, endMinute: 720, slotDuration: 15, maxPatientsPerSlot: 1, isActive: true });
  });
});

const as = (uid) => env.authenticatedContext(uid, { email: 'x@y.test' }).firestore();

function booking(db, uid, id, extra = {}) {
  const slotLockId = `drA_${dayKey}_${minute}_0`;
  const patientLockId = `${uid}_${dayKey}_${minute}`;
  const batch = writeBatch(db);
  batch.set(doc(db, `appointments/${id}`), {
    patientId: uid, patientName: 'Name', hospitalId: 'apollo', hospitalName: 'apollo',
    branchId: 'apolloB', branchName: 'apolloB', doctorId: 'drA', doctorName: 'Dr A',
    departmentId: '', scheduleId: 's1', dayKey, minute, seat: 0, startAt,
    appointmentDate: '', timeSlot: '', appointmentType: 'Consultation', reason: 'r',
    status: 'pending', slotLockId, patientLockId,
    createdAt: serverTimestamp(), updatedAt: serverTimestamp(), ...extra,
  });
  batch.set(doc(db, `slotLocks/${slotLockId}`), { appointmentId: id, hospitalId: 'apollo', doctorId: 'drA', dayKey, minute });
  batch.set(doc(db, `patientLocks/${patientLockId}`), { appointmentId: id, patientId: uid });
  return batch.commit();
}

const ofHospital = (db, col, h) => getDocs(query(collection(db, col), where('hospitalId', '==', h)));

test('super admin reaches both hospitals', async () => {
  await assertSucceeds(getDoc(doc(as('super'), 'hospitals/apollo')));
  await assertSucceeds(getDoc(doc(as('super'), 'hospitals/miot')));
});

test('admins are isolated from each other', async () => {
  await assertSucceeds(ofHospital(as('apolloAdmin'), 'branches', 'apollo'));
  await assertSucceeds(ofHospital(as('miotAdmin'), 'branches', 'miot'));
  await assertFails(ofHospital(as('apolloAdmin'), 'branches', 'miot'));
  await assertFails(ofHospital(as('miotAdmin'), 'branches', 'apollo'));
  await assertFails(ofHospital(as('apolloAdmin'), 'appointments', 'miot'));
  await assertFails(updateDoc(doc(as('apolloAdmin'), 'branches/miotB'), { name: 'x' }));
});

test('role escalation is denied', async () => {
  await assertFails(updateDoc(doc(as('apolloAdmin'), 'users/apolloAdmin'), { role: 'superAdmin' }));
  await assertFails(updateDoc(doc(as('apolloAdmin'), 'users/apolloAdmin'), { hospitalId: 'miot' }));
  await assertFails(updateDoc(doc(as('drA'), 'users/drA'), { assignedBranchIds: ['miotB'] }));
  await assertFails(setDoc(doc(as('evil'), 'users/evil'), { uid: 'evil', ...person('superAdmin') }));
  await assertFails(setDoc(doc(as('apolloAdmin'), 'users/n'), { uid: 'n', ...person('hospitalAdmin', 'apollo') }));
  await assertFails(setDoc(doc(as('apolloAdmin'), 'hospitals/new'), { name: 'n', createdBy: 'apolloAdmin' }));
});

test('patient books, duplicate seat is refused', async () => {
  await assertSucceeds(booking(as('p1'), 'p1', 'a1'));
  await assertFails(booking(as('p2'), 'p2', 'a2'));
});

test('appointment without its locks, or outside the schedule, is refused', async () => {
  await assertFails(booking(as('p1'), 'p1', 'a1', { minute: 545 }));
  await assertFails(booking(as('p1'), 'p1', 'a1', { seat: 1 }));
  await assertFails(booking(as('p1'), 'p1', 'a1', { status: 'confirmed' }));
});

test('appointment access', async () => {
  await booking(as('p1'), 'p1', 'a1');
  await assertSucceeds(getDoc(doc(as('p1'), 'appointments/a1')));
  await assertSucceeds(getDoc(doc(as('drA'), 'appointments/a1')));
  await assertSucceeds(getDoc(doc(as('apolloAdmin'), 'appointments/a1')));
  await assertFails(getDoc(doc(as('p2'), 'appointments/a1')));
  await assertFails(getDoc(doc(as('drM'), 'appointments/a1')));
  await assertFails(getDoc(doc(as('miotAdmin'), 'appointments/a1')));
});

test('cancelling frees the seat', async () => {
  await booking(as('p1'), 'p1', 'a1');
  const db = as('p1');
  await assertFails(updateDoc(doc(db, 'appointments/a1'), { status: 'cancelled' }));
  const batch = writeBatch(db);
  batch.update(doc(db, 'appointments/a1'), { status: 'cancelled', updatedAt: serverTimestamp() });
  batch.delete(doc(db, `slotLocks/drA_${dayKey}_${minute}_0`));
  batch.delete(doc(db, `patientLocks/p1_${dayKey}_${minute}`));
  await assertSucceeds(batch.commit());
  await assertSucceeds(booking(as('p2'), 'p2', 'a2'));
});

test('prescriptions are private to patient and treating doctor', async () => {
  await booking(as('p1'), 'p1', 'a1');
  await assertSucceeds(updateDoc(doc(as('drA'), 'appointments/a1'), { status: 'confirmed' }));
  const db = as('drA');
  const batch = writeBatch(db);
  batch.set(doc(db, 'prescriptions/a1'), { appointmentId: 'a1', patientId: 'p1', doctorId: 'drA', hospitalId: 'apollo', branchId: 'apolloB', diagnosis: 'd' });
  batch.update(doc(db, 'appointments/a1'), { status: 'completed' });
  await assertSucceeds(batch.commit());
  await assertSucceeds(getDoc(doc(as('p1'), 'prescriptions/a1')));
  for (const other of ['p2', 'drM', 'apolloAdmin', 'super']) {
    await assertFails(getDoc(doc(as(other), 'prescriptions/a1')));
  }
});

test('deactivated hospital blocks its admin and new bookings', async () => {
  await assertSucceeds(updateDoc(doc(as('super'), 'hospitals/apollo'), { isActive: false }));
  await assertFails(ofHospital(as('apolloAdmin'), 'appointments', 'apollo'));
  await assertFails(booking(as('p1'), 'p1', 'a1'));
});

test('role-level user edit and delete rules', async () => {
  // Super admin can edit and delete hospitalAdmin, doctor, and patient, never self.
  await assertSucceeds(updateDoc(doc(as('super'), 'users/p1'), { name: 'Edited Patient' }));
  await assertSucceeds(updateDoc(doc(as('super'), 'users/drA'), { name: 'Edited Dr', isActive: false }));
  await assertFails(deleteDoc(doc(as('super'), 'users/super')));
  await assertSucceeds(deleteDoc(doc(as('super'), 'users/miotAdmin')));
  await assertSucceeds(deleteDoc(doc(as('super'), 'users/p2')));

  // Hospital admin can delete only doctors in their own hospital.
  await assertFails(deleteDoc(doc(as('apolloAdmin'), 'users/drM')));
  await assertFails(deleteDoc(doc(as('apolloAdmin'), 'users/p1')));
  await assertFails(deleteDoc(doc(as('apolloAdmin'), 'users/apolloAdmin')));
  const batch = writeBatch(as('apolloAdmin'));
  batch.delete(doc(as('apolloAdmin'), 'users/drA'));
  batch.delete(doc(as('apolloAdmin'), 'doctors/drA'));
  await assertSucceeds(batch.commit());

  // Doctors and patients cannot delete users.
  await assertFails(deleteDoc(doc(as('p1'), 'users/p1')));
  await assertFails(deleteDoc(doc(as('drM'), 'users/p1')));
});
