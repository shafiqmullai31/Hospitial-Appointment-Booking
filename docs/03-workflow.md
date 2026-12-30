# System workflow

1. **Bootstrap:** the project owner creates the super admin in the Firebase Console.
2. **Onboarding:** super admin creates a hospital, then its hospital admin (who receives a password e-mail).
3. **Set-up:** hospital admin adds branches, departments, doctors and weekly or one-date sessions.
4. **Patient:** registers, searches by name, city or department, picks hospital, branch, doctor, date and slot.
5. **Booking:** a transaction creates the appointment, one seat lock and one patient/time lock.
   Status is `pending`, or `confirmed` if the hospital auto-confirms.
6. **Decision:** hospital admin (or doctor, if allowed) approves or rejects. Patient may cancel before the cut-off.
7. **Consultation:** doctor enters diagnosis and medicines; prescription and `completed` status are saved together.
8. **Records:** patient reads the prescription in Medical history.

Status transitions: `pending -> confirmed | rejected | cancelled`, `confirmed -> cancelled | completed`.
Rejected, cancelled and completed are final.

Times are entered and shown as the branch's wall-clock time. Each branch stores a fixed UTC offset
(no daylight-saving support).
