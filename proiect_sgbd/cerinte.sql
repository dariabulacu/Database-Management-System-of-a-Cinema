--CERINTA 6
SET SERVEROUTPUT ON;

CREATE OR REPLACE PROCEDURE RAPORT_FILM(
    p_titlu_film IN FILM.TITLU%TYPE
) IS
    TYPE t_preturi_bilete IS TABLE OF BILET.PRET_FINAL%TYPE;
    v_preturi_bilete t_preturi_bilete := t_preturi_bilete();

    TYPE t_distributie IS VARRAY(3) OF VARCHAR2(100);
    v_distributie t_distributie := t_distributie();

    TYPE t_categorii is TABLE OF NUMBER INDEX BY VARCHAR2(100);
    v_categorii t_categorii;

    v_film_id FILM.FILM_ID%TYPE;
    v_indx VARCHAR2(100);
    v_indx_actori NUMBER := 1;
    v_total_incasari BILET.PRET_FINAL%TYPE := 0 ;
BEGIN

    BEGIN
        SELECT FILM_ID
        INTO v_film_id
        FROM FILM
        WHERE UPPER(TITLU) = UPPER(p_titlu_film);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Filmul cu titlul ' || p_titlu_film || ' nu există in acest cinematograf.');
            RETURN;
    END;

    SELECT B.PRET_FINAL
    BULK COLLECT INTO v_preturi_bilete
    FROM BILET B
    JOIN ECRANIZARE E ON B.ECRANIZARE_ID = E.ECRANIZARE_ID
    JOIN REZERVARE R ON B.REZERVARE_ID = R.REZERVARE_ID
    WHERE UPPER(R.STATUS) = 'FINALIZAT' AND E.FILM_ID = v_film_id;

    IF v_preturi_bilete.COUNT > 0 THEN
        FOR I IN v_preturi_bilete.FIRST .. v_preturi_bilete.LAST LOOP
            v_total_incasari := v_total_incasari + v_preturi_bilete(I);
            end loop;
        DBMS_OUTPUT.PUT_LINE('Numărul total de încasări pentru filmul ' || p_titlu_film || ' este de ' || v_preturi_bilete.COUNT || ' cu suma totală de ' || v_total_incasari || ' lei.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Nu există încasări pentru filmul selectat.');
    END IF;
    v_distributie.EXTEND();
    SELECT F.REGIZOR
    INTO v_distributie(v_indx_actori)
    FROM FILM F
    WHERE FILM_ID = v_film_id;

    FOR REC IN (
        SELECT A.PRENUME || ' ' || A.NUME AS NUME_COMPLET
        FROM ACTOR A
        JOIN DISTRIBUTIE D ON A.ACTOR_ID = D.ACTOR_ID
        WHERE D.FILM_ID = v_film_id
        FETCH FIRST 2 ROWS ONLY
        ) LOOP
            v_distributie.EXTEND();
            v_indx_actori := v_indx_actori + 1;
            v_distributie(v_indx_actori) := REC.NUME_COMPLET;
        end loop;
    DBMS_OUTPUT.PUT_LINE('Distribuția pentru filmul ' || p_titlu_film || ' este: ');
    DBMS_OUTPUT.PUT_LINE('Regizor: ' || v_distributie(1));
    FOR I IN 2 .. v_indx_actori LOOP
        DBMS_OUTPUT.PUT_LINE('Actor: ' || v_distributie(I));
        end loop;
    FOR REC IN (
        SELECT C.TIP, COUNT(B.BILET_ID) AS TOTAL
        FROM CATEGORIE_PRET C
        JOIN BILET B ON C.CATEGORIE_ID = B.CATEGORIE_ID
        JOIN ECRANIZARE E ON B.ECRANIZARE_ID = E.ECRANIZARE_ID
        JOIN REZERVARE R ON B.REZERVARE_ID = R.REZERVARE_ID
        WHERE E.FILM_ID = v_film_id AND UPPER(R.STATUS) = 'FINALIZAT'
        GROUP BY C.TIP
    ) LOOP
        v_categorii(REC.TIP) := REC.TOTAL;
        end loop;
    v_indx := v_categorii.FIRST;
    IF v_indx IS NOT NULL THEN
        WHILE v_indx IS NOT NULL LOOP
            DBMS_OUTPUT.PUT_LINE('Categoria ' || v_indx || ' a vândut un număr total de ' || v_categorii(v_indx) || ' bilet/e.');
            v_indx := v_categorii.NEXT(v_indx);
            end loop;
end if;
    IF v_categorii.COUNT = 0 THEN
        DBMS_OUTPUT.PUT_LINE('Nu există demografice pentru filmul selectat!');
    end if;
    EXCEPTION
        WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Eroare în generarea raportului ' || SQLERRM);

end;

--TEST CASE-URI CERINTA 6

BEGIN
    RAPORT_FILM('The Shining');
end;

BEGIN
    RAPORT_FILM('Kill Bill');
end;

BEGIN
    RAPORT_FILM('Grand Hotel Budapest');
end;

--CERINTA 7

CREATE OR REPLACE PROCEDURE PROGRAM_CINEMA IS
    CURSOR filme_programate (p_film_id FILM.FILM_ID%TYPE) IS
        SELECT E.DATA_ORA_START, S.NUME_SALA, E.LOCURI_DISPONIBILE, E.PRET_BILET
        FROM ECRANIZARE E
        JOIN SALA S ON E.SALA_ID = S.SALA_ID
        WHERE E.FILM_ID = p_film_id AND E.DATA_ORA_START > SYSDATE
        ORDER BY E.DATA_ORA_START;
    v_detalii_ecranizare filme_programate%ROWTYPE;
    v_gasit BOOLEAN;
BEGIN
    FOR r_film IN (
        SELECT FILM_ID, TITLU, REGIZOR
        FROM FILM
        ORDER BY TITLU
        ) LOOP
        DBMS_OUTPUT.PUT_LINE('Filmul cu titlul ' || r_film.TITLU || ' || Regizat de ' || r_film.REGIZOR);
        OPEN filme_programate(r_film.FILM_ID);
        v_gasit := FALSE;
        LOOP
            FETCH filme_programate INTO v_detalii_ecranizare;
            EXIT WHEN filme_programate%NOTFOUND;
            v_gasit := TRUE;
            DBMS_OUTPUT.PUT_LINE('Data și ora ecranizării ' || TO_CHAR(v_detalii_ecranizare.DATA_ORA_START, 'DD-MM-YYYY HH24:MI ') ||  v_detalii_ecranizare.NUME_SALA || ' || Numărul de locuri disponibile ' || v_detalii_ecranizare.LOCURI_DISPONIBILE || '  || Preț bilet ' || v_detalii_ecranizare.PRET_BILET);
        end loop;
        IF v_gasit = FALSE THEN
            DBMS_OUTPUT.PUT_LINE('Filmul cu titlul ' || r_film.TITLU || ' nu are ecranizări viitoare.');
        end if;
                CLOSE filme_programate;

        end loop;
end;

--TEST CASE CERINTA 7

BEGIN
    PROGRAM_CINEMA;
end;

--CERINTA 8

CREATE OR REPLACE FUNCTION STATISTICA_FILM(p_film_titlu IN FILM.TITLU%TYPE, p_data_film IN DATE) RETURN VARCHAR2 IS
    v_raport VARCHAR2(100);
    v_data TIMESTAMP;
    v_err_mess EXCEPTION;
BEGIN
    SELECT E.DATA_ORA_START,
           CASE
            WHEN E.LOCURI_DISPONIBILE = 0 THEN 'PROFIT MAXIM : '
            WHEN ((S.CAPACITATE - E.LOCURI_DISPONIBILE) / S.CAPACITATE >= 0.5) THEN 'PROFIT : '
            ELSE 'PIERDERE : '
        END
        || ' Capacitate ocupată din sală : ' || ROUND(((S.CAPACITATE - E.LOCURI_DISPONIBILE) /S.CAPACITATE) * 100, 1) || '%'
        || ' Încasare maximă : ' || ((S.CAPACITATE - E.LOCURI_DISPONIBILE) * E.PRET_BILET) || ' lei.'

    INTO v_data, v_raport
    FROM FILM F
    JOIN ECRANIZARE E ON F.FILM_ID = E.FILM_ID
    JOIN SALA S ON E.SALA_ID = S.SALA_ID
    WHERE UPPER(F.TITLU) = UPPER (p_film_titlu) AND TRUNC (E.DATA_ORA_START) = TRUNC (p_data_film);

    IF v_data < SYSDATE THEN
        RAISE v_err_mess;
    end if;

    RETURN v_raport;

    EXCEPTION
        WHEN v_err_mess THEN
            RETURN 'EROARE : Filmul a fost difuzat în trecut. Calculul statisticii nu este relevant pentru această cerință.';
        WHEN NO_DATA_FOUND THEN
           RETURN 'EROARE : Filmul cu titlul ' || p_film_titlu || ' nu figurează în data de ' || TO_CHAR( p_data_film, 'MM-DD-YYYY');
        WHEN TOO_MANY_ROWS THEN
            RETURN 'EROARE : Filmul este difuzat de mai multe ori în ziua aleasă.';
        WHEN OTHERS THEN
            RETURN 'EROARE : ' || SQLERRM;
end;
/
--TEST CASE CERINTA 8
BEGIN
    DBMS_OUTPUT.PUT_LINE(STATISTICA_FILM('The Shining', TO_DATE('13-11-2025', 'DD-MM-YYYY')));

    DBMS_OUTPUT.PUT_LINE(STATISTICA_FILM('La Haine', TO_DATE('15-02-2026', 'DD-MM-YYYY')));

    DBMS_OUTPUT.PUT_LINE(STATISTICA_FILM('Pulp Fiction', TO_DATE('01-01-2030', 'DD-MM-YYYY')));

    DBMS_OUTPUT.PUT_LINE(STATISTICA_FILM('The Godfather', TO_DATE('13-02-2026', 'DD-MM-YYYY')));
end;
/

--CERINTA 9


CREATE OR REPLACE PROCEDURE RAPORT_CLIENT(p_email IN VARCHAR2, p_regizor IN VARCHAR2) IS
    e_email_invalid EXCEPTION;
    e_nu_exista_regizor EXCEPTION;
    e_client_inactiv EXCEPTION;
    e_nu_exista_ecranizari EXCEPTION;
    v_nr_rezervari NUMBER :=0;
    v_regizor NUMBER;
    v_nr_difuzari NUMBER :=0;
    TYPE t_preturi_ecranizare IS TABLE OF NUMBER INDEX BY FILM.TITLU%TYPE;
    t_ecranizare_regizor t_preturi_ecranizare;
    v_indx FILM.TITLU%TYPE;

    BEGIN
        IF NOT REGEXP_LIKE(p_email, '^[A-Za-z0-9._]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$') THEN
            RAISE e_email_invalid;
        end if;

        SELECT COUNT(*)
        INTO v_regizor
        FROM FILM
        WHERE UPPER(REGIZOR) = UPPER(p_regizor);

        IF v_regizor = 0 THEN
            RAISE e_nu_exista_regizor;
        ELSE
            FOR REC IN (
                SELECT F.TITLU, NVL(SUM(B.PRET_FINAL),0) AS TOTAL
                FROM FILM F
                         JOIN ECRANIZARE E ON F.FILM_ID = E.FILM_ID
                         JOIN BILET B ON E.ECRANIZARE_ID = B.ECRANIZARE_ID
                WHERE UPPER(REGIZOR) = UPPER(p_regizor)
                GROUP BY F.TITLU
            ) LOOP
                t_ecranizare_regizor(REC.TITLU) :=  REC.TOTAL;
            end loop;
            v_indx := t_ecranizare_regizor.FIRST;
            IF v_indx IS NULL THEN
                RAISE e_nu_exista_ecranizari;
            ELSE
                DBMS_OUTPUT.PUT_LINE('Regizorul ' || p_regizor || ' a avut următoarele ecranizări: ');
                WHILE v_indx IS NOT NULL LOOP
                    DBMS_OUTPUT.PUT_LINE(v_indx || ' cu un preț total de ' || t_ecranizare_regizor(v_indx) || ' lei în încasări.');
                    v_indx := t_ecranizare_regizor.NEXT(v_indx);
                    end loop;
            end if;

        end if;

        SELECT COUNT(DISTINCT(R.REZERVARE_ID))
        INTO v_nr_rezervari
        FROM REZERVARE R
        JOIN CLIENT C ON R.CLIENT_ID = C.CLIENT_ID
        JOIN BILET B ON R.REZERVARE_ID = B.REZERVARE_ID
        JOIN ECRANIZARE E ON B.ECRANIZARE_ID = E.ECRANIZARE_ID
        JOIN FILM F ON E.FILM_ID = F.FILM_ID
        WHERE UPPER(F.REGIZOR) = UPPER(p_regizor) AND UPPER(C.EMAIL) = UPPER(p_email) AND UPPER(R.STATUS) = 'FINALIZAT';

        SELECT COUNT(DISTINCT(E.ECRANIZARE_ID))
        INTO v_nr_difuzari
        FROM ECRANIZARE E
        JOIN FILM F ON E.FILM_ID = F.FILM_ID
        WHERE UPPER(F.REGIZOR) = UPPER(p_regizor) AND E.DATA_ORA_START < SYSDATE;


        IF v_nr_difuzari * 0.5 < v_nr_rezervari THEN
            DBMS_OUTPUT.PUT_LINE('Clientul este eligibil pentru voucher cadou la următoarea ecranizare a regizorului ' || p_regizor);
        ELSE
            IF v_nr_rezervari = 0 THEN
                RAISE e_client_inactiv;
            ELSE
                DBMS_OUTPUT.PUT_LINE('Clientul nu este eligibil pentru voucher cadou la următoarea ecranizare a regizorului ' || p_regizor);
            end if;
        end if;

        EXCEPTION
            WHEN e_email_invalid THEN
            RAISE_APPLICATION_ERROR(-20002,'EROARE : E-mail invalid!') ;
            WHEN e_nu_exista_regizor THEN
            RAISE_APPLICATION_ERROR(-20003,'EROARE : Regizorul nu există în lista de difuzări la cinema-ul selectat!') ;
            WHEN e_nu_exista_ecranizari THEN
            RAISE_APPLICATION_ERROR(-20004,'EROARE : Regizorul nu a avut filme difuzate până la momentul prezent!') ;
            WHEN e_client_inactiv THEN
            RAISE_APPLICATION_ERROR(-20005,'EROARE : Clientul este inactiv!') ;
            WHEN OTHERS THEN
            RAISE_APPLICATION_ERROR(-20006,'EROARE : ' || SQLERRM) ;
    end;

/
--TEST CASE CERINTA 9

BEGIN
    RAPORT_CLIENT('email_fara_arond.com', 'Stanley Kubrick');
END;
/
BEGIN
    RAPORT_CLIENT('mihaistan@gmail.com', 'Steven Spielberg');
END;
/
BEGIN
    RAPORT_CLIENT('mihaistan@gmail.com', 'Paul Thomas Anderson');
END;
/
BEGIN
    RAPORT_CLIENT('analaur@yahoo.com', 'Stanley Kubrick');
END;
/
BEGIN
    RAPORT_CLIENT('mihaistan@gmail.com', 'Brian De Palma');
    RAPORT_CLIENT('popaandrei@yahoo.com', 'Stanley Kubrick');
END;
/


--CERINTA 11

CREATE OR REPLACE TRIGGER TRIGGER_SALA_DISPONIBILA
BEFORE INSERT OR UPDATE ON ECRANIZARE
FOR EACH ROW
DECLARE
    PRAGMA AUTONOMOUS_TRANSACTION;
    v_count NUMBER;
    v_durata_noua NUMBER;
    v_final_nou TIMESTAMP;
BEGIN
    SELECT DURATA_MINUTE
    INTO v_durata_noua
    FROM FILM F
    WHERE F.FILM_ID = :NEW.FILM_ID;

    v_final_nou := :NEW.DATA_ORA_START + NUMTODSINTERVAL(v_durata_noua, 'MINUTE');


    SELECT COUNT(*)
    INTO v_count
    FROM ECRANIZARE E
    JOIN FILM F ON E.FILM_ID = F.FILM_ID
    WHERE E.SALA_ID = :NEW.SALA_ID
      AND E.ECRANIZARE_ID <> NVL(:NEW.ECRANIZARE_ID, -1)
      AND (
            :NEW.DATA_ORA_START < (E.DATA_ORA_START + NUMTODSINTERVAL(F.DURATA_MINUTE, 'MINUTE'))
            AND
            v_final_nou > E.DATA_ORA_START
      );

    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(-20006, 'Sala introdusă este deja ocupată în acest interval orar!');
    END IF;
    COMMIT;
END;
/

--TEST CASE CERINTA 11
BEGIN

    INSERT INTO ECRANIZARE(
        FILM_ID, SALA_ID, ANGAJAT_ID,
        DATA_ORA_START, LOCURI_DISPONIBILE, PRET_BILET
    ) VALUES (
        1, 1, 2,
        TIMESTAMP '2026-02-13 19:30:00',
        450, 50
    );
END;
/

--CERINTA 10
CREATE OR REPLACE TRIGGER TRIGGER_ANGAJAT_OCUPAT
AFTER INSERT OR UPDATE ON ECRANIZARE
DECLARE
    v_conflicte NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_conflicte
    FROM ECRANIZARE E1
    JOIN FILM F1 ON E1.FILM_ID = F1.FILM_ID
    JOIN ECRANIZARE E2 ON E1.ANGAJAT_ID = E2.ANGAJAT_ID
    JOIN FILM F2 ON E2.FILM_ID = F2.FILM_ID
    WHERE E1.ECRANIZARE_ID < E2.ECRANIZARE_ID
      AND (
          E1.DATA_ORA_START < E2.DATA_ORA_START + NUMTODSINTERVAL(F2.DURATA_MINUTE, 'MINUTE')
          AND
          E1.DATA_ORA_START + NUMTODSINTERVAL(F1.DURATA_MINUTE, 'MINUTE') > E2.DATA_ORA_START
      );

    IF v_conflicte > 0 THEN
        RAISE_APPLICATION_ERROR(-20007, 'Eroare :''Angajatul selectat nu poate fi repartizat la mai multe ecranizări simultan!');
    END IF;
END;
/
--TEST CASE CERINTA 10
BEGIN
    INSERT INTO ECRANIZARE (FILM_ID,SALA_ID,ANGAJAT_ID, DATA_ORA_START,LOCURI_DISPONIBILE,PRET_BILET) VALUES (2, 2,  1,   TIMESTAMP '2026-02-13 19:30:00', 100,40);
    ROLLBACK;
END;
/
DROP TRIGGER TRIGGER_ANGAJAT_OCUPAT;

/


--CERINTA 12

CREATE OR REPLACE TRIGGER TRIGGER_PROTECTIE_TABEL
BEFORE DROP ON SCHEMA
BEGIN
    IF ORA_DICT_OBJ_TYPE = 'TABLE' THEN
        IF ORA_DICT_OBJ_NAME IN ('BILET', 'REZERVARE', 'ECRANIZARE', 'ANGAJAT') THEN
            RAISE_APPLICATION_ERROR(-20008, 'EROARE: Nu aveți dreptul de a șterge un tabel cu informații financiare sau operaționale.');
        end if;
    end if;
end;

-- TEST CASE CERINTA 12
DROP TABLE BILET;


