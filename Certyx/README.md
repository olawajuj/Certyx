# Certyx Smart Contract

A comprehensive blockchain-based educational credential and course management system built on the Stacks blockchain using Clarity smart contracts.

## Overview

Certyx is a decentralized education platform that enables instructors to create courses, students to enroll and earn achievements, and accredited institutions to validate credentials. All transactions and credentials are recorded immutably on the blockchain, ensuring transparency and tamper-proof educational records.

## Features

### Core Functionality

- **Course Management**: Create, publish, and manage educational courses
- **Student Enrollment**: Enroll in courses with STX payments
- **Achievement Tracking**: Record and validate student achievements
- **Credential Accreditation**: Official validation of courses by authorized institutions
- **Revenue Management**: Instructors can claim revenue from their courses
- **Learner Profiles**: Comprehensive tracking of student progress and merit points

### Security Features

- Role-based access control (Admin, Instructors, Accreditors, Students)
- System-wide operational toggle for emergency situations
- Authorization validation for sensitive operations
- Secure fund management with contract-held STX

## Smart Contract Architecture

### Constants

```clarity
system-admin: The deployer of the contract with administrative privileges
credential-cost: 1 STX (1,000,000 microSTX) - fee for course accreditation
```

### Error Codes

- `u400`: Admin privileges required
- `u401`: Resource not found
- `u402`: Unauthorized access
- `u403`: Invalid parameter
- `u404`: Duplicate record
- `u405`: Invalid progression state
- `u406`: Insufficient funds
- `u407`: System not operational

### Course Progression States

1. **Draft (0)**: Course created but not published
2. **Published (1)**: Course available for enrollment
3. **Concluded (2)**: Course completed, ready for accreditation
4. **Accredited (3)**: Course officially validated by an accreditor
5. **Archived (4)**: Course no longer active

## Data Structures

### Educational Courses
Stores comprehensive course information including instructor, title, syllabus, fees, revenue, and accreditation status.

### Course Achievements
Records student achievements with performance metrics, validation status, and accreditor information.

### Course Enrollments
Tracks student enrollments with tuition payments and enrollment timestamps.

### Learner Records
Maintains student profiles with merit points, investment totals, and course completion statistics.

### Credential Accreditors
Registry of authorized institutions that can validate courses and achievements.

## Public Functions

### Student Functions

#### `register-learner`
```clarity
(register-learner (full-name (string-ascii 100)))
```
Creates a learner profile for tracking educational progress.

**Parameters:**
- `full-name`: Student's full name

**Returns:** `(ok true)` on success

#### `enroll-in-course`
```clarity
(enroll-in-course (course-id uint) (tuition-paid uint))
```
Enrolls a student in a published course.

**Parameters:**
- `course-id`: ID of the course to enroll in
- `tuition-paid`: Amount of STX to pay (in microSTX)

**Requirements:**
- Course must be in "Published" state
- Payment must be greater than 0
- STX transferred from student to contract

**Returns:** `(ok true)` on successful enrollment

### Instructor Functions

#### `publish-course`
```clarity
(publish-course (course-title (string-ascii 100)) 
                (syllabus (string-ascii 500)) 
                (subject-area (string-ascii 50)) 
                (enrollment-fee uint))
```
Creates a new course in draft state.

**Parameters:**
- `course-title`: Name of the course
- `syllabus`: Course description and curriculum
- `subject-area`: Academic field or category
- `enrollment-fee`: Fee in microSTX

**Returns:** Course ID on success

#### `make-course-available`
```clarity
(make-course-available (course-id uint))
```
Changes course status from draft to published, making it available for enrollment.

**Requirements:**
- Must be course instructor
- Course must be in "Draft" state

#### `conclude-course`
```clarity
(conclude-course (course-id uint))
```
Marks a course as completed, enabling accreditation and revenue claims.

**Requirements:**
- Must be course instructor
- Course must be in "Published" state

#### `record-achievement`
```clarity
(record-achievement (course-id uint) 
                     (achievement-name (string-ascii 100)) 
                     (performance-value uint) 
                     (grade-unit (string-ascii 20)))
```
Records a student achievement for validation.

**Parameters:**
- `course-id`: Associated course
- `achievement-name`: Type of achievement (e.g., "Final Exam", "Project")
- `performance-value`: Numerical score
- `grade-unit`: Unit of measurement (e.g., "percentage", "points")

**Requirements:**
- Must be course instructor
- Course must be published or later

#### `claim-revenue`
```clarity
(claim-revenue (course-id uint) (amount uint))
```
Allows instructor to withdraw earned revenue.

**Requirements:**
- Must be course instructor
- Course must be concluded or accredited
- Amount must not exceed available revenue

### Accreditor Functions

#### `validate-achievement`
```clarity
(validate-achievement (course-id uint) (achievement-id uint))
```
Officially validates a student achievement.

**Requirements:**
- Must be validated accreditor
- Achievement must exist

#### `accredit-course`
```clarity
(accredit-course (course-id uint))
```
Provides official accreditation to a concluded course.

**Requirements:**
- Must be validated accreditor
- Course must be in "Concluded" state
- Pays 1 STX accreditation fee
- Awards 10 merit points to instructor

### Admin Functions

#### `validate-accreditor`
```clarity
(validate-accreditor (accreditor principal))
```
Authorizes an institution to accredit courses.

**Requirements:** System admin only

#### `invalidate-accreditor`
```clarity
(invalidate-accreditor (accreditor principal))
```
Revokes accreditation privileges.

**Requirements:** System admin only

#### `update-credential-cost`
```clarity
(update-credential-cost (cost uint))
```
Updates the fee for course accreditation.

**Requirements:** System admin only

#### `toggle-system-status`
```clarity
(toggle-system-status (operational bool))
```
Enables or disables all system operations (emergency control).

**Requirements:** System admin only

## Read-Only Functions

### `get-course`
Returns complete course information by ID.

### `get-achievement`
Retrieves achievement details by course and achievement ID.

### `get-enrollment`
Returns enrollment information for a specific student and course.

### `get-learner-record`
Retrieves complete learner profile and statistics.

### `is-validated-accreditor`
Checks if a principal has accreditation privileges.

### `get-system-metrics`
Returns system-wide statistics including total courses, achievements, and operational status.

### `get-system-vault`
Returns the total STX balance held by the contract.

## Merit Point System

Students and instructors earn merit points for various activities:

- **Enrollment**: +1 merit point per course enrollment
- **Course Completion (Instructor)**: +5 merit points when concluding a course
- **Course Accreditation (Instructor)**: +10 merit points when course is accredited

Merit points can be used to gamify the learning experience and potentially unlock future features.

## Usage Examples

### Creating and Publishing a Course

```clarity
;; Register as a learner
(contract-call? .learnchain register-learner "John Doe")

;; Create a course
(contract-call? .learnchain publish-course 
  "Introduction to Blockchain" 
  "Learn the fundamentals of blockchain technology"
  "Computer Science"
  u5000000) ;; 5 STX enrollment fee

;; Make course available
(contract-call? .learnchain make-course-available u1)
```

### Student Enrollment Flow

```clarity
;; Register as learner
(contract-call? .learnchain register-learner "Jane Smith")

;; Enroll in course
(contract-call? .learnchain enroll-in-course u1 u5000000)
```

### Recording and Validating Achievements

```clarity
;; Instructor records achievement
(contract-call? .learnchain record-achievement 
  u1 
  "Final Exam" 
  u95 
  "percentage")

;; Accreditor validates achievement
(contract-call? .learnchain validate-achievement u1 u1)
```

### Course Accreditation

```clarity
;; Instructor concludes course
(contract-call? .learnchain conclude-course u1)

;; Accreditor validates course (pays 1 STX)
(contract-call? .learnchain accredit-course u1)

;; Instructor claims revenue
(contract-call? .learnchain claim-revenue u1 u5000000)
```

## Security Considerations

1. **Access Control**: All sensitive operations verify caller permissions
2. **State Validation**: Functions check progression states before allowing transitions
3. **Fund Safety**: STX held in contract until instructors claim revenue
4. **Admin Controls**: Emergency shutdown capability via system-operational flag
5. **Immutable Records**: All credentials and achievements are permanently recorded

## Deployment

1. Deploy contract to Stacks blockchain
2. Contract deployer becomes system admin
3. Admin validates initial accreditors
4. System is operational and ready for use

## Future Enhancements

- NFT-based certificates for completed courses
- Peer review system for course quality
- Decentralized governance for admin decisions
- Integration with traditional educational institutions
- Token rewards for high-merit learners
- Course recommendations based on learner history