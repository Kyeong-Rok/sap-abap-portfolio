*&---------------------------------------------------------------------*
*& Report Z1_SRV_PAS08_03
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
REPORT Z1_SRV_PAS08_03.

*SELECT carrid, connid, fldate, price
*  FROM sflight
*  INTO TABLE @DATA(lt_flight)
*  UP TO 10 ROWS
*  WHERE carrid = 'AA'
*  ORDER BY fldate DESCENDING.
*
*LOOP AT lt_flight INTO DATA(ls_flight).
*  WRITE: / ls_flight-carrid,
*           ls_flight-connid,
*           ls_flight-fldate,
*           ls_flight-price.
*ENDLOOP.
*
*
*CLEAR: ls_flight, lt_flight.
*
*SELECT carrid, connid, price
*  FROM sflight
*  INTO CORRESPONDING FIELDS OF TABLE @lt_flight
* WHERE carrid IN ('AA','LH')
*   AND price BETWEEN 300 AND 700.
*
*LOOP AT lt_flight INTO ls_flight.
*  WRITE: / ls_flight-carrid,
*           ls_flight-connid,
*           ls_flight-price.
*ENDLOOP.


*DATA: lt_flight LIKE TABLE OF sflight,
*      ls_flight LIKE sflight.


SELECT carrid, connid, fldate, price
  FROM sflight
  INTO TABLE @DATA(lt_flight)
 WHERE carrid = 'LH'
   AND price > 500.
WRITE:/ sy-dbcnt.

CLEAR: lt_flight.

SELECT carrid, connid, fldate, price
  FROM sflight
  UP TO 5 ROWS
  INTO TABLE @lt_flight
 WHERE carrid IN ('AA', 'LH')
   AND price BETWEEN 300 AND 800
 ORDER BY fldate DESCENDING.

WRITE:/ sy-dbcnt.
LOOP AT lt_flight INTO DATA(ls_flight).
  WRITE: / ls_flight-carrid,
           ls_flight-connid,
           ls_flight-fldate,
           ls_flight-price.
ENDLOOP.

CLEAR: lt_flight, ls_flight.

SELECT carrid
  FROM sflight
  INTO TABLE @lt_flight
* UP TO 1 ROWS
 WHERE price > 700
   AND fldate >= '20200101'.

WRITE: / sy-dbcnt.

IF sy-subrc = 0.
  WRITE: / '정상 조회 완료'.
ENDIF.
