# database-week-8-assignment
# Clinic Booking System – MySQL Schema

A full-featured relational database schema for a clinic booking system.

## What’s inside
- Patients & one-to-one `patient_profile`
- Doctors & `specialties` (many-to-many via `doctor_specialty`)
- `appointments` with status, time validation, room allocation
- Billable `services` per appointment (`appointment_services`)
- `prescriptions` (header + `prescription_items`)
- `invoices` with computed `total`, and `payments`

## How to run (MySQL 8.0+)
```bash
# 1) Log into MySQL
mysql -u <user> -p

# 2) Run the SQL file
SOURCE /absolute/path/to/clinic_db.sql;
