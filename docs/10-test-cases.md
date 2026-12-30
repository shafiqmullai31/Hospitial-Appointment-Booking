# Test cases

Record the result of each. "Auto" = covered by a written test (not yet executed).

| # | Case | Expected | How |
|---|---|---|---|
| 1 | Patient registration | Lands on patient home | Manual |
| 2 | Login as each role | Correct dashboard | Manual |
| 3 | Wrong password | Error message | Manual |
| 4 | Deactivated account | Blocked with message | Manual |
| 5 | Password reset | E-mail or emulator link | Manual |
| 6 | Apollo admin reads MIOT | Denied | Auto (rules) |
| 7 | MIOT admin reads Apollo | Denied | Auto |
| 8 | Super admin reads both | Allowed | Auto |
| 9 | Patient searches both hospitals | Both found | Manual |
| 10 | Role / hospital escalation | Denied | Auto |
| 11 | Branch doctor list | Only that branch's doctors | Manual |
| 12 | Inactive branch | Not offered for booking | Manual |
| 13 | Successful booking | Pending appointment | Auto |
| 14 | Invalid slot or seat | Denied | Auto |
| 15 | Same seat twice / full slot | Denied | Auto |
| 16 | Same patient, same time | "Already have an appointment" | Manual |
| 17 | Cancel | Seat becomes free | Auto |
| 18 | Reject | Seat becomes free | Manual |
| 19 | Complete with prescription | Status completed | Auto |
| 20 | Patient views own prescription | Allowed | Auto |
| 21 | Other patient, other doctor, admin view it | Denied | Auto |
| 22 | Deactivated hospital | Admin and booking blocked | Auto |
| 23 | Slot generation, time format, route guard | Pass | Auto (`flutter test`) |
| 24 | Reminder 2 hours before confirmed visit | Notification shown | Manual, real device |
