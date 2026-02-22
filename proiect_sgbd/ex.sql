DECLARE
    v_angajat EMPLOYEES.FIRST_NAME%TYPE;
    v_hire_date EMPLOYEES.HIRE_DATE%TYPE;
    CURSOR c_info_ang IS
        SELECT FIRST_NAME, HIRE_DATE FROM EMPLOYEES;
BEGIN
    OPEN c_info_ang;
    LOOP
        FETCH c_info_ang INTO v_angajat, v_hire_date;
        EXIT WHEN c_info_ang%NOTFOUND;
    end loop;
    CLOSE c_info_ang;
end;


--deci se declara niste date pt cursor, apoi cursorul cu CURSOR c_name_cursor IS SELECT --- apoi se deschide cursorul se incepe un loop
-- in care dau fetch la chestii in cursor verific daca mai am la ce linii sa dau fetch si apoi inchid cursorul

CREATE OR REPLACE PROCEDURE RAPORT_FILM(p_film_titlu IS FILM.TITLU%TYPE) IS
    TYPE t_preturi_bilet IS TABLE OF BILET.PRET_FINAL%TYPE;
    v_preturi_bilet t_preturi_bilet := t_preturi_bilet();

    TYPE t_distributie IS VARRAY(3) OF VARCHAR2(100);
    v_distributie t_distributie := t_distributie();

    TYPE t_categorii IS TABLE OF NUMBER INDEX BY VARCHAR2(100);
    v_categorii t_categorii;

    v_film_id FILM.FILM_ID%TYPE;
    v_suma_totala NUMBER := 0;
    v_indx_actori NUMBER :=2;
        v_indx VARCHAR2(100);
BEGIN
    SELECT FILM_ID
    INTO v_film_id
    FROM FILM
    WHERE UPPER(TITLU) = UPPER(p_film_titlu);

    EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20050, 'Filmul selectat nu a avut difuzari in acest cinematograf');

    SELECT B.PRET_FINAL
    BULK COLLECT INTO v_preturi_bilet
    FROM BILET B
    JOIN REZERVARE R ON B.REZERVARE_ID = R.REZERVARE_ID
    JOIN ECRANIZARE E ON B.ECRANIZARE_ID = E.ECRANIZARE_ID
    WHERE UPPER(R.STATUS) = 'FINALIZAT' AND E.FILM_ID = v_film_id;
    IF v_preturi_bilet.COUNT > 0 THEN
        FOR I IN 1..v_preturi_bilet.COUNT LOOP
            v_suma_totala := v_suma_totala + v_preturi_bilet(I);
            end loop;
        DBMS_OUTPUT.PUT_LINE('Suma totala incasata pentru acest film este de ' || v_suma_totala);
    ELSE
        DBMS_OUTPUT.PUT_LINE('Nu au existat incasari pentru filmul cu numele ' || p_film_titlu);
    end if;

    v_distributie.extend();
    SELECT REGIZOR
    INTO v_distributie(1)
    FROM FILM
    WHERE FILM_ID = v_film_id;

    FOR REC IN (
        SELECT A.PRENUME || ' ' || A.NUME AS NUME_COMPLET
        FROM ACTOR A
        JOIN DISTRIBUTIE D ON A.ACTOR_ID = D.ACTOR_ID
        WHERE D.FILM_ID = v_film_id
        FETCH FIRST 2 ROWS ONLY
        ) LOOP
            v_distributie.extend();
            v_distributie(v_indx_actori) := REC.NUME_COMPLET;
            v_indx_actori := v_indx_actori + 1;
        end loop;
        DBMS_OUTPUT.PUT_LINE('Regizorul pentru filmul ' || p_film_titlu || ' este ' || v_distributie(1));
        FOR I IN 2..3 LOOP
            DBMS_OUTPUT.PUT_LINE('Actor ' || v_distributie(I));
            end loop;

        FOR REC IN (
            SELECT C.TIP, COUNT(B.BILET_ID) AS TOTAL
            FROM CATEGORIE_PRET C
            JOIN BILET B ON C.CATEGORIE_ID = B.CATEGORIE_ID
            JOIN ECRANIZARE E ON B.ECRANIZARE_ID = E.ECRANIZARE_ID
            JOIN REZERVARE R ON B.REZERVARE_ID = R.REZERVARE_ID
            WHERE UPPER(R.STATUS) = 'FINALIZAT' AND E.FILM_ID = v_film_id
            GROUP BY C.TIP
            )LOOP
            v_categorii(REC.TIP) := REC.TOTAL;
            end loop;
            v_indx := v_categorii.FIRST;
            IF v_indx IS NOT NULL THEN
                WHILE v_indx IS NOT NULL LOOP
                    DBMS_OUTPUT.PUT_LINE('Categoria ' || v_indx || ' a vandut ' || v_categorii(v_indx));
                    v_indx := v_categorii.NEXT(v_indx);
                    end loop;
            end if;
end;

    --CURSOR

CREATE OR REPLACE PROCEDURE DETALII_FILM IS
    CURSOR detalii_ecranizare (p_film_id FILM.FILM_ID%TYPE) IS
    SELECT E.DATA_ORA_START, S.NUME_SALA, E.LOCURI_DISPONIBILE, E.PRET_BILET
    FROM ECRANIZARE E
    JOIN SALA S ON E.SALA_ID = S.SALA_ID
    WHERE E.FILM_ID = p_film_id AND E.DATA_ORA_START > SYSDATE
    ORDER BY E.DATA_ORA_START;
    v_detalii_ecranizare detalii_ecranizare%ROWTYPE;
BEGIN
    FOR REC_FILM IN (
        SELECT FILM_ID, TITLU, REGIZOR
        FROM FILM
        ORDER BY TITLU)
        LOOP
        DBMS_OUTPUT.PUT_LINE('Filmul cu titlul ' || REC_FILM.TITLU || ' , regizat de catre ' || REC_FILM.REGIZOR);
        OPEN detalii_ecranizare(REC_FILM.FILM_ID);
        v_gasit := FALSE;
        LOOP
            FETCH detalii_ecranizare INTO v_detalii_ecranizare;
            EXIT WHEN detalii_ecranizare%NOTFOUND;
            v_gasit := TRUE;
            DBMS
        end loop;
        end loop;
end;

CREATE OR REPLACE TRIGGER STERGERE_BILET
AFTER DELETE ON BILET
FOR EACH ROW
BEGIN
    UPDATE ECRANIZARE SET LOCURI_DISPONIBILE = LOCURI_DISPONIBILE +1
    WHERE ECRANIZARE_ID = :OLD.ECRANIZARE_ID;
end;
