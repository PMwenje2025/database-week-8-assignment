-- Clinic Booking System (MySQL 8.0+)
-- Features:
-- - Patients & one-to-one PatientProfile
-- - Doctors, Specialties (many-to-many)
-- - Appointments with room assignment & status
-- - Billable Services per appointment
-- - Prescriptions (header + items)
-- - Invoicing & Payments with computed total

-- 1) Create database
CREATE DATABASE IF NOT EXISTS clinic_mgmt CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE clinic_mgmt;

-- 2) Core reference tables
CREATE TABLE specialties (
  specialty_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE doctors (
  doctor_id INT AUTO_INCREMENT PRIMARY KEY,
  first_name VARCHAR(80) NOT NULL,
  last_name  VARCHAR(80) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  phone VARCHAR(20) UNIQUE,
  license_number VARCHAR(50) NOT NULL UNIQUE,
  hired_date DATE NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE doctor_specialty (
  doctor_id INT NOT NULL,
  specialty_id INT NOT NULL,
  PRIMARY KEY (doctor_id, specialty_id),
  CONSTRAINT fk_ds_doctor
    FOREIGN KEY (doctor_id) REFERENCES doctors(doctor_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT fk_ds_specialty
    FOREIGN KEY (specialty_id) REFERENCES specialties(specialty_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE
);

CREATE TABLE rooms (
  room_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(50) NOT NULL UNIQUE,
  type ENUM('Consultation','Procedure','Telemedicine','Other') NOT NULL DEFAULT 'Consultation'
);

-- 3) Patients & one-to-one profile
CREATE TABLE patients (
  patient_id INT AUTO_INCREMENT PRIMARY KEY,
  national_id VARCHAR(20) UNIQUE,
  first_name VARCHAR(80) NOT NULL,
  last_name  VARCHAR(80) NOT NULL,
  date_of_birth DATE NOT NULL,
  sex ENUM('M','F','Other') NOT NULL,
  phone VARCHAR(20) UNIQUE,
  email VARCHAR(255) UNIQUE,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- One-to-one: patient_profile shares PK with patients.patient_id
CREATE TABLE patient_profile (
  patient_id INT PRIMARY KEY,
  blood_group ENUM('A+','A-','B+','B-','AB+','AB-','O+','O-'),
  allergies TEXT,
  insurance_provider VARCHAR(100),
  insurance_number VARCHAR(50) UNIQUE,
  address_line VARCHAR(255),
  city VARCHAR(100),
  county VARCHAR(100),
  postal_code VARCHAR(20),
  CONSTRAINT fk_profile_patient
    FOREIGN KEY (patient_id) REFERENCES patients(patient_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE
);

-- 4) Appointments
CREATE TABLE appointments (
  appointment_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  patient_id INT NOT NULL,
  doctor_id INT NOT NULL,
  room_id INT NULL,
  scheduled_start DATETIME NOT NULL,
  scheduled_end   DATETIME NOT NULL,
  status ENUM('Scheduled','CheckedIn','Completed','Cancelled','NoShow') NOT NULL DEFAULT 'Scheduled',
  reason VARCHAR(255),
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_appt_time CHECK (scheduled_end > scheduled_start),
  CONSTRAINT fk_appt_patient
    FOREIGN KEY (patient_id) REFERENCES patients(patient_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE,
  CONSTRAINT fk_appt_doctor
    FOREIGN KEY (doctor_id) REFERENCES doctors(doctor_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE,
  CONSTRAINT fk_appt_room
    FOREIGN KEY (room_id) REFERENCES rooms(room_id)
    ON DELETE SET NULL
    ON UPDATE CASCADE,
  -- Prevent double-booking exact same slot for a doctor
  UNIQUE KEY uq_doctor_slot (doctor_id, scheduled_start, scheduled_end)
);

CREATE INDEX idx_appt_patient ON appointments(patient_id);
CREATE INDEX idx_appt_doctor ON appointments(doctor_id);

-- 5) Billable services per appointment
CREATE TABLE services (
  service_id INT AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(20) NOT NULL UNIQUE,
  name VARCHAR(100) NOT NULL,
  base_price DECIMAL(10,2) NOT NULL,
  CONSTRAINT chk_service_price CHECK (base_price >= 0)
);

CREATE TABLE appointment_services (
  appointment_id BIGINT NOT NULL,
  service_id INT NOT NULL,
  quantity INT NOT NULL DEFAULT 1,
  unit_price DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (appointment_id, service_id),
  CONSTRAINT chk_as_qty CHECK (quantity > 0),
  CONSTRAINT chk_as_price CHECK (unit_price >= 0),
  CONSTRAINT fk_as_appt
    FOREIGN KEY (appointment_id) REFERENCES appointments(appointment_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT fk_as_service
    FOREIGN KEY (service_id) REFERENCES services(service_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE
);

-- 6) Medications & prescriptions
CREATE TABLE medications (
  medication_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(100) NOT NULL UNIQUE,
  form ENUM('Tablet','Capsule','Syrup','Injection','Cream','Other') NOT NULL DEFAULT 'Tablet'
);

-- One-to-one: one prescription per appointment
CREATE TABLE prescriptions (
  prescription_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  appointment_id BIGINT NOT NULL UNIQUE,
  notes TEXT,
  issued_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_rx_appt
    FOREIGN KEY (appointment_id) REFERENCES appointments(appointment_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE
);

CREATE TABLE prescription_items (
  prescription_id BIGINT NOT NULL,
  medication_id INT NOT NULL,
  dosage VARCHAR(100) NOT NULL,      -- e.g., "500 mg"
  frequency VARCHAR(100) NOT NULL,   -- e.g., "2x daily"
  duration_days INT NOT NULL,
  PRIMARY KEY (prescription_id, medication_id),
  CONSTRAINT chk_duration CHECK (duration_days > 0),
  CONSTRAINT fk_rxi_rx
    FOREIGN KEY (prescription_id) REFERENCES prescriptions(prescription_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT fk_rxi_med
    FOREIGN KEY (medication_id) REFERENCES medications(medication_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE
);

-- 7) Invoicing & payments
-- One-to-one: one invoice per appointment
CREATE TABLE invoices (
  invoice_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  appointment_id BIGINT NOT NULL UNIQUE,
  invoice_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  subtotal DECIMAL(10,2) NOT NULL,
  discount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  tax DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  total DECIMAL(10,2) AS (subtotal - discount + tax) STORED,
  status ENUM('Unpaid','PartiallyPaid','Paid','Voided') NOT NULL DEFAULT 'Unpaid',
  CONSTRAINT chk_subtotal CHECK (subtotal >= 0),
  CONSTRAINT chk_discount CHECK (discount >= 0),
  CONSTRAINT chk_tax CHECK (tax >= 0),
  CONSTRAINT fk_inv_appt
    FOREIGN KEY (appointment_id) REFERENCES appointments(appointment_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE
);

CREATE TABLE payments (
  payment_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  invoice_id BIGINT NOT NULL,
  amount DECIMAL(10,2) NOT NULL,
  method ENUM('Cash','Card','MobileMoney','BankTransfer','Insurance') NOT NULL,
  paid_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_payment_amount CHECK (amount > 0),
  CONSTRAINT fk_pay_invoice
    FOREIGN KEY (invoice_id) REFERENCES invoices(invoice_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE
);

CREATE INDEX idx_payment_invoice ON payments(invoice_id);

-- 8) Optional seed values (safe to comment out if you want a pure DDL file)
INSERT INTO specialties (name) VALUES
  ('General Practice'), ('Pediatrics'), ('Obstetrics & Gynecology'),
  ('Dermatology'), ('Cardiology');

INSERT INTO services (code, name, base_price) VALUES
  ('CONSULT','Consultation',1500.00),
  ('FOLLOWUP','Follow-up Visit',800.00),
  ('ECG','Electrocardiogram',2500.00);

