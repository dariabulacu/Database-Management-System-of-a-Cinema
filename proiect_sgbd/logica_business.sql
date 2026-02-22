CREATE OR REPLACE TRIGGER TRIGGER_BILET
BEFORE INSERT ON BILET
FOR EACH ROW
DECLARE
    v_locuri_disponibile NUMBER;
    v_pret_bilet NUMBER;
    v_discount NUMBER;
BEGIN
    SELECT LOCURI_DISPONIBILE, PRET_BILET
    INTO v_locuri_disponibile, v_pret_bilet
    FROM ECRANIZARE
    WHERE ECRANIZARE_ID = :NEW.ECRANIZARE_ID;

    IF v_locuri_disponibile <= 0 THEN
        RAISE_APPLICATION_ERROR(-20009, 'Numărul de locuri pentru ecranizarea selectată este epuizat.');
    END IF;

    SELECT PROCENT_DISCOUNT
    INTO v_discount
    FROM CATEGORIE_PRET
    WHERE CATEGORIE_ID = :NEW.CATEGORIE_ID;

    :NEW.PRET_FINAL := v_pret_bilet * v_discount;

    UPDATE ECRANIZARE
    SET LOCURI_DISPONIBILE = LOCURI_DISPONIBILE - 1
    WHERE ECRANIZARE_ID = :NEW.ECRANIZARE_ID;
END;
/
--TEST CASE
-- BEGIN
--
--     INSERT INTO ECRANIZARE(FILM_ID, SALA_ID, ANGAJAT_ID, DATA_ORA_START, LOCURI_DISPONIBILE, PRET_BILET ) VALUES (1, 1, 2, TIMESTAMP '2026-02-13 19:30:00', 450, 50 );
-- END;
-- /

CREATE OR REPLACE PROCEDURE VERIFICA_SI_ANULEAZA(p_rezervare_id IN NUMBER) IS
    v_count NUMBER := 0;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM BILET
    WHERE REZERVARE_ID = p_rezervare_id;

    IF v_count = 0 THEN
        DELETE FROM REZERVARE WHERE REZERVARE_ID = p_rezervare_id;
    END IF;
    COMMIT;
END;
/

CREATE OR REPLACE TRIGGER TRIGGER_EXPIRARE
AFTER INSERT ON REZERVARE
FOR EACH ROW
DECLARE
    PRAGMA AUTONOMOUS_TRANSACTION;
    v_job VARCHAR2(100);
BEGIN
    v_job := 'CHECK_REZERVARE_' || :NEW.REZERVARE_ID;

    DBMS_SCHEDULER.CREATE_JOB(
        job_name => v_job,
        job_type => 'PLSQL_BLOCK',
        job_action => 'BEGIN VERIFICA_SI_ANULEAZA (' || :NEW.REZERVARE_ID || '); END;',
        start_date => SYSTIMESTAMP + INTERVAL '15' MINUTE,
        enabled => TRUE,
        auto_drop => TRUE,
        comments => 'Job one-time generat automat de trigger'
    );
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        NULL;
END;
/



CREATE OR REPLACE TRIGGER TRG_BLOCARE_FILME_INCEPUTE
BEFORE INSERT ON BILET
FOR EACH ROW
DECLARE
    v_data_start DATE;
    v_status VARCHAR2(100);
BEGIN
    SELECT STATUS
    INTO v_status
    FROM REZERVARE
    WHERE REZERVARE_ID = :NEW.REZERVARE_ID;

    SELECT DATA_ORA_START
    INTO v_data_start
    FROM ECRANIZARE
    WHERE ECRANIZARE_ID = :NEW.ECRANIZARE_ID;

    IF (SYSDATE >= v_data_start AND v_status != 'Finalizat') THEN
        RAISE_APPLICATION_ERROR(-20025, 'EROARE: Nu se pot face rezervări la filme care au început deja sau sunt din trecut!');
    END IF;
END;
/
--TEST CASE
-- DECLARE
--     v_rez_id NUMBER;
--     v_ecr_id NUMBER;
-- BEGIN
--     INSERT INTO REZERVARE (CLIENT_ID, STATUS) VALUES (1, 'Activ')
--     RETURNING REZERVARE_ID INTO v_rez_id;
--
--     INSERT INTO ECRANIZARE (FILM_ID, SALA_ID, ANGAJAT_ID, DATA_ORA_START, LOCURI_DISPONIBILE, PRET_BILET)
--     VALUES (1, 1, 1, SYSDATE - 1, 100, 50)
--     RETURNING ECRANIZARE_ID INTO v_ecr_id;
--
--     BEGIN
--         INSERT INTO BILET (REZERVARE_ID, ECRANIZARE_ID, CATEGORIE_ID, LOC_RAND, LOC_NR, PRET_FINAL)
--         VALUES (v_rez_id, v_ecr_id, 1, 'X', 99, 0);
--     EXCEPTION
--         WHEN OTHERS THEN
--             DELETE FROM REZERVARE WHERE REZERVARE_ID = v_rez_id;
--             DELETE FROM ECRANIZARE WHERE ECRANIZARE_ID = v_ecr_id;
--             COMMIT;
--             RAISE;
--     END;
-- END;
-- /

CREATE OR REPLACE TRIGGER TRG_REZERVARE_ANULARE_COMPLET
AFTER UPDATE OF STATUS ON REZERVARE
FOR EACH ROW
BEGIN
    IF :NEW.STATUS = 'Anulat' AND :OLD.STATUS != 'Anulat' THEN
        FOR bilet IN (SELECT ECRANIZARE_ID FROM BILET WHERE REZERVARE_ID = :NEW.REZERVARE_ID) LOOP
            UPDATE ECRANIZARE
            SET LOCURI_DISPONIBILE = LOCURI_DISPONIBILE + 1
            WHERE ECRANIZARE_ID = bilet.ECRANIZARE_ID;
        END LOOP;

        DELETE FROM BILET
        WHERE REZERVARE_ID = :NEW.REZERVARE_ID;
    END IF;
END;
/


CREATE OR REPLACE TRIGGER TRIGGER_ECRANIZARI_DIFERITE
BEFORE INSERT ON BILET
FOR EACH ROW
DECLARE
    PRAGMA AUTONOMOUS_TRANSACTION;
    v_start_nou DATE;
    v_final_nou DATE;
    v_durata_minute NUMBER;
    v_count NUMBER;
BEGIN
    SELECT F.DURATA_MINUTE, E.DATA_ORA_START
    INTO v_durata_minute, v_start_nou
    FROM ECRANIZARE E
    JOIN FILM F ON E.FILM_ID = F.FILM_ID
    WHERE E.ECRANIZARE_ID = :NEW.ECRANIZARE_ID;

    v_final_nou := v_start_nou + NUMTODSINTERVAL(v_durata_minute, 'MINUTE');

    SELECT COUNT(*)
    INTO v_count
    FROM BILET B
    JOIN ECRANIZARE E ON B.ECRANIZARE_ID = E.ECRANIZARE_ID
    JOIN FILM F ON E.FILM_ID = F.FILM_ID
    WHERE B.REZERVARE_ID = :NEW.REZERVARE_ID
      AND B.ECRANIZARE_ID != :NEW.ECRANIZARE_ID
      AND (v_start_nou < (E.DATA_ORA_START + NUMTODSINTERVAL(F.DURATA_MINUTE, 'MINUTE'))
           AND v_final_nou > E.DATA_ORA_START);

    IF v_count > 0 THEN
        COMMIT;
        RAISE_APPLICATION_ERROR(-20026, 'Nu se pot achiziționa bilete pe aceeași rezervare pentru bilete aflate în intervale orare suprapuse.');
    END IF;
    COMMIT;
END;
/

--TEST CASE
-- DECLARE
--     v_sala1 NUMBER;
--     v_sala2 NUMBER;
--     v_rez_id NUMBER;
--     v_ecr1_id NUMBER;
--     v_ecr2_id NUMBER;
-- BEGIN
--     SELECT MIN(SALA_ID), MAX(SALA_ID) INTO v_sala1, v_sala2 FROM SALA;
--
--     INSERT INTO REZERVARE (CLIENT_ID, STATUS)
--     VALUES ((SELECT CLIENT_ID FROM CLIENT WHERE ROWNUM=1), 'Activ')
--     RETURNING REZERVARE_ID INTO v_rez_id;
--     COMMIT;
--
--     INSERT INTO ECRANIZARE (FILM_ID, SALA_ID, ANGAJAT_ID, DATA_ORA_START, LOCURI_DISPONIBILE, PRET_BILET)
--     VALUES ((SELECT FILM_ID FROM FILM WHERE ROWNUM=1), v_sala1, 1, TIMESTAMP '2030-01-01 10:00:00', 100, 50)
--     RETURNING ECRANIZARE_ID INTO v_ecr1_id;
--
--     INSERT INTO ECRANIZARE (FILM_ID, SALA_ID, ANGAJAT_ID, DATA_ORA_START, LOCURI_DISPONIBILE, PRET_BILET)
--     VALUES ((SELECT FILM_ID FROM FILM WHERE ROWNUM=1), v_sala2, 1, TIMESTAMP '2030-01-01 10:30:00', 100, 50)
--     RETURNING ECRANIZARE_ID INTO v_ecr2_id;
--     COMMIT;
--
--     INSERT INTO BILET (REZERVARE_ID, ECRANIZARE_ID, CATEGORIE_ID, LOC_RAND, LOC_NR, PRET_FINAL)
--     VALUES (v_rez_id, v_ecr1_id, 1, 'X', 1, 0);
--     COMMIT;
--
--     BEGIN
--         INSERT INTO BILET (REZERVARE_ID, ECRANIZARE_ID, CATEGORIE_ID, LOC_RAND, LOC_NR, PRET_FINAL)
--         VALUES (v_rez_id, v_ecr2_id, 1, 'Y', 1, 0);
--
--     EXCEPTION
--         WHEN OTHERS THEN
--             DELETE FROM BILET WHERE REZERVARE_ID = v_rez_id;
--             DELETE FROM REZERVARE WHERE REZERVARE_ID = v_rez_id;
--             DELETE FROM ECRANIZARE WHERE ECRANIZARE_ID IN (v_ecr1_id, v_ecr2_id);
--             COMMIT;
--             RAISE;
--     END;
-- END;
-- /


--COMPOUND TRIGGERS PENTRU INLOCUIREA DE PRAGMA AUTONOMOUS_TRANSACTION
--ok deci ca sa inteleg mai bine basically se rezolva in urmatorul mod

CREATE OR REPLACE TRIGGER TRIGGER_CMP_SALA_DISPONIBILA
FOR INSERT OR UPDATE ON ECRANIZARE
COMPOUND TRIGGER
    TYPE t_record_ecranizare IS RECORD (
        ecranizare_id ECRANIZARE.ECRANIZARE_ID%TYPE,
        film_id ECRANIZARE.FILM_ID%TYPE,
        sala_id ECRANIZARE.SALA_ID%TYPE,
        data_start ECRANIZARE.DATA_ORA_START%TYPE
        );
    TYPE t_ecranizari IS TABLE OF t_record_ecranizare INDEX BY PLS_INTEGER;
    v_ecranizari t_ecranizari;
    v_indx PLS_INTEGER := 0 ;
    AFTER EACH ROW IS
        BEGIN
         v_indx := v_indx + 1;
         v_ecranizari(v_indx).ecranizare_id := :NEW.ECRANIZARE_ID;
         v_ecranizari(v_indx).film_id := :NEW.FILM_ID;
         v_ecranizari(v_indx).sala_id := :NEW.SALA_ID;
         v_ecranizari(v_indx).data_start := :NEW.DATA_ORA_START;
    end AFTER EACH ROW ;
    AFTER STATEMENT IS
    v_durata NUMBER;
    v_final TIMESTAMP;
    v_count NUMBER;
    BEGIN
        FOR I IN 1..v_ecranizari.COUNT LOOP
            SELECT DURATA_MINUTE
            FROM FILM F
            WHERE F.FILM_ID = v_ecranizari(I).film_id;

            v_final := v_ecranizari(I).data_start + NUMTODSINTERVAL(v_durata, 'MINUTE');

            SELECT COUNT(*)
            INTO v_count
            FROM ECRANIZARE E
            JOIN FILM F ON E.FILM_ID = F.FILM_ID
            WHERE F.FILM_ID = v_ecranizari(I).film_id AND E.ECRANIZARE_ID != NVL(v_ecranizari(I).ecranizare_id,-1) AND (
                v_final > E.DATA_ORA_START AND v_ecranizari(I).data_start < E.DATA_ORA_START + NUMTODSINTERVAL(F.DURATA_MINUTE, 'MINUTE')

                );
            IF v_count > 0 THEN
                RAISE_APPLICATION_ERROR(-20005,'SALA OCUPATA');
            end if;
            end loop;
            end after statement ;
    end;


--COMPOUND TRIGGER PENTRU FAPTUL CA NU PUTEM AVEM BILETE PE ACEEASI REZERVARE PENTRU ECRANIZARI SUPRAPUSE

CREATE OR REPLACE TRIGGER TRIGGER_CMP_ECRANIZARI_DIFERITE
FOR INSERT ON BILET
COMPOUND TRIGGER
    TYPE t_record_bilet IS RECORD
                           (
    bilet_id BILET.BILET_ID%TYPE,
    ecranizare_id BILET.ECRANIZARE_ID%TYPE,
    rezervare_id BILET.REZERVARE_ID%TYPE
    );
    TYPE t_tablou_bilete IS TABLE OF t_record_bilet INDEX BY PLS_INTEGER;
    v_colectie_bilete t_tablou_bilete;
    v_indx PLS_INTEGER:=0;
    AFTER EACH ROW IS
        BEGIN
        v_indx := v_indx + 1;
        v_colectie_bilete(v_indx).bilet_id := :NEW.BILET_ID;
        v_colectie_bilete(v_indx).rezervare_id := NEW.REZERVARE_ID;
        v_colectie_bilete(v_indx).ecranizare_id := NEW.ECRANIZARE_ID;
    end AFTER EACH ROW;
    AFTER STATEMENT IS
        v_count NUMBER;
        v_data_start_nou TIMESTAMP;
        v_final_nou TIMESTAMP;
        v_durata_nou NUMBER;
    BEGIN
        FOR I IN 1..v_colectie_bilete.COUNT LOOP
            SELECT F.DURATA_MINUTE, E.DATA_ORA_START
            INTO v_durata_nou, v_data_start_nou
            FROM FILM F
            JOIN ECRANIZARE E ON F.FILM_ID = E.FILM_ID
            WHERE E.ECRANIZARE_ID = v_colectie_bilete(I).ecranizare_id;

            v_final_nou := v_data_start_nou + NUMTODSINTERVAL(v_durata_nou, 'MINUTE');
            SELECT COUNT(*)
            INTO v_count
            FROM BILET B
            JOIN ECRANIZARE E ON B.ECRANIZARE_ID = E.ECRANIZARE_ID
            JOIN FILM F ON E.FILM_ID = F.FILM_ID
            WHERE E.ECRANIZARE_ID != NVL(v_colectie_bilete(I).ecranizare_id,-1) AND B.REZERVARE_ID = v_colectie_bilete(I).rezervare_id AND (
                v_final_nou > E.DATA_ORA_START AND v_data_start_nou < E.DATA_ORA_START + NUMTODSINTERVAL(F.DURATA_MINUTE, 'MINUTE')
                );
            IF v_count > 0 THEN
                RAISE_APPLICATION_ERROR(-20010, 'Nu se pot cumpara bilete pe aceeasi rezervare pentru ecranizari care se intersecteaza.');
            end if;
            end loop;
            END AFTER STATEMENT;
    end;



--COMPOUND TRIGGER PENTRU ANULAREA UNEI REZERVARI
CREATE OR REPLACE TRIGGER TRIGGER_CMP_EXPIRARE
FOR INSERT ON REZERVARE
COMPOUND TRIGGER
    TYPE t_rec_rezervari IS RECORD (
        rezervare_id REZERVARE.REZERVARE_ID%TYPE
                               );
    TYPE t_rezervari IS TABLE OF t_rec_rezervari INDEX BY PLS_INTEGER;
    v_colectie_rezervari t_rezervari;
    v_indx PLS_INTEGER :=0;
    AFTER EACH ROW IS
        BEGIN
        v_indx := v_indx + 1;
        v_colectie_rezervari(v_indx).rezervare_id := :NEW.REZERVARE_ID;
    end AFTER EACH ROW ;
    AFTER STATEMENT IS
    v_job_name VARCHAR2(100);
    BEGIN
        FOR I IN 1..v_colectie_rezervari.COUNT LOOP
            v_job_name := 'CHECK_REZ_' || v_colectie_rezervari(I) || '_' || TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF');
            DBMS_SCHEDULER.CREATE_JOB(
                job_name        => v_job_name,
                job_type        => 'PLSQL_BLOCK',
                job_action      => 'BEGIN VERIFICA_SI_ANULEAZA(' || v_colectie_rezervari(I) || '); END;',
                start_date      => SYSTIMESTAMP + INTERVAL '15' MINUTE,
                enabled         => TRUE,
                auto_drop       => TRUE,
                comments        => 'Auto-delete job'
            );
end loop;
        end after statement ;
    end;



