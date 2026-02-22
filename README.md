# Database Management System of a Cinema (SGBD Project)

This project implements a complete database management system for a cinema using Oracle SQL and PL/SQL. It includes the database schema design, data integrity constraints, and complex business logic handled through triggers, stored procedures, and scheduled jobs.

## Project Structure

- **`schema.sql`**: Contains the DDL statements for creating tables and constraints.
- **`logica_business.sql`**: Contains PL/SQL logic including Triggers, Stored Procedures, and Scheduler Jobs.
- **`cerinte.sql`**: Specific implementations for project requirements (e.g., complex reporting procedures).
- **`populare_date.sql`**: Scripts for populating the database with test data.
- **`ex.sql`**: Additional exercises and examples of PL/SQL usage (cursors, loops).

## Database Schema

The database model consists of the following relational entities:

- **ACTOR / FILM / DISTRIBUTIE**: Manages movie details, actors, and their roles (Principal, Secundar, Cameo).
- **SALA**: Cinema halls with specific types (IMAX, 3D, 4DX, VIP, Standard) and capacities.
- **ANGAJAT**: Staff members with roles (Manager, Casier, Tehnician, etc.).
- **CLIENT**: Registered customers.
- **ECRANIZARE (Screening)**: Specific showtimes for films in specific halls.
- **REZERVARE (Reservation)**: Customer bookings with status management (Activ, Anulat, Finalizat).
- **BILET (Ticket)**: Individual tickets linked to reservations and price categories.
- **CATEGORIE_PRET**: Pricing tiers (Student, Pensionar, Adult, etc.) with discount rules.

## Business Logic & Features

The system implements robust logic to ensure data consistency and automate processes:

### 1. Automatic Seat & Price Management (`TRIGGER_BILET`)
- Automatically validates seat availability before issuing a ticket.
- Calculates the final ticket price based on the base price and the client's discount category.
- Updates the count of available seats in the screening table upon ticket creation.

### 2. Reservation Expiration System (`TRIGGER_EXPIRARE` & `VERIFICA_SI_ANULEAZA`)
- **Automated Job**: When a reservation is created, a distinct Scheduler Job is spawned.
- **Logic**: Checks the reservation status after 15 minutes. If not confirmed/finalized, the reservation is automatically cancelled to free up resources.

### 3. Prevention of Invalid Bookings (`TRG_BLOCARE_FILME_INCEPUTE`)
- Prevents users from creating reservations or buying tickets for movies that have already started.

### 4. Smart Cancellation (`TRG_REZERVARE_ANULARE_COMPLET`)
- When a reservation status changes to 'Anulat':
  - Automatically restores the available seat count for the screening.
  - Deletes the associated tickets from the database.

### 5. Conflict Detection
- **Screening Overlap (`TRIGGER_CMP_SALA_DISPONIBILA`)**: A Compound Trigger that ensures a hall cannot host two movies at the same time (calculating overlap based on start time and duration).
- **Ticket Overlap (`TRIGGER_CMP_ECRANIZARI_DIFERITE`)**: Ensures a single reservation cannot contain tickets for different movies playing at the same time (preventing impossible schedules for clients).

### 6. Complex Reporting (`RAPORT_FILM`)
- A reusable procedure that generates a detailed report for a specific movie title.
- **Metrics**: Total revenue, number of tickets sold per category, full cast and director list.
- **Tech Stack**: Uses PL/SQL Collections (Nested Tables, Varrays, Associative Arrays) to process and display data.

## Usage

1. **Initialization**: Run `schema.sql` to build the tables.
2. **Data Loading**: Run `populare_date.sql` to add sample data.
3. **Logic Installation**: Run `logica_business.sql` to compile all triggers and procedures.
4. **Testing**: Use the test cases provided in the comments of the SQL files or `ex.sql` to verify functionality.
