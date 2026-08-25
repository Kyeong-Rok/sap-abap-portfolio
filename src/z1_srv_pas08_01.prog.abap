*&---------------------------------------------------------------------*
*& Report Z1_SRV_PAS08_01
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
REPORT Z1_SRV_PAS08_01.

DATA lt_std TYPE TABLE OF sflight.

DATA ls_flight TYPE sflight.

SELECT * FROM sflight
  INTO TABLE lt_std.

" 읽기 전 반드시 SORT 필요!
SORT lt_std BY carrid connid.

READ TABLE lt_std
  WITH KEY carrid = 'AA'
           connid = '0017'
  BINARY SEARCH
  INTO ls_flight.
IF sy-subrc = 0.
  WRITE: / ls_flight-price.
ENDIF.

DATA lt_sort TYPE SORTED TABLE
  OF sflight
  WITH NON-UNIQUE KEY carrid connid.
*DATA ls_flight TYPE sflight.

SELECT * FROM sflight
  INTO TABLE lt_sort.
" 삽입 시 자동 정렬됨

" SORT 없이 바로 READ 가능
READ TABLE lt_sort
  WITH KEY carrid = 'AA'
           connid = '0017'
  INTO ls_flight.
IF sy-subrc = 0.
  WRITE: / ls_flight-price.
ENDIF.

DATA lt_hash TYPE HASHED TABLE
  OF sflight
  WITH UNIQUE KEY carrid connid
                  fldate.
*DATA ls_flight TYPE sflight.

SELECT * FROM sflight
  INTO TABLE lt_hash.
" 해시 알고리즘으로 자동 관리

" WITH TABLE KEY 사용
READ TABLE lt_hash
  WITH TABLE KEY carrid = 'AA'
                 connid = '0017'
                 fldate = '20210916'
  INTO ls_flight.
IF sy-subrc = 0.
  WRITE: / ls_flight-price.
ENDIF.
