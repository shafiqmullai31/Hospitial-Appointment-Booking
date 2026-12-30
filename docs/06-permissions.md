# Role and permission matrix

Own = own hospital (staff) or own records (patient/doctor).

| Action | Super admin | Hospital admin | Doctor | Patient |
|---|---|---|---|---|
| Create hospital | Yes | No | No | No |
| Edit hospital | All | Own, limited fields | No | No |
| Create hospital admin | Yes | No | No | No |
| Branches, departments | All | Own | Read own | Read |
| Create doctor | No | Own | No | No |
| Schedules | Read | Own | On/off if allowed | Read |
| Book appointment | No | No | No | Yes |
| Read appointments | All | Own | Assigned | Own |
| Change status | No | Approve, reject, cancel | Approve/reject if allowed, complete | Cancel before cut-off |
| Write prescription | No | No | Assigned appointment | No |
| Read prescription | No | No | Ones they wrote | Own |
| Audit log | Read | Append | No | No |

The super admin can see appointment records (including patient name and reason) for platform reports.
