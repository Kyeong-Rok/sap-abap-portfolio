*&---------------------------------------------------------------------*
*& Report ZPAS08_OOP_04_03
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
REPORT ZPAS08_OOP_04_03.

TABLES ekko.

DATA: gt_ekko TYPE TABLE OF ekko.

" Selection Screen 정의
SELECTION-SCREEN BEGIN OF BLOCK b1
  WITH FRAME TITLE TEXT-001.
  SELECT-OPTIONS:
    s_bukrs FOR ekko-bukrs OBLIGATORY,
    s_ebeln FOR ekko-ebeln,
    s_aedat FOR ekko-aedat.
SELECTION-SCREEN END OF BLOCK b1.

START-OF-SELECTION.
  " 사용자 입력으로 조회
  SELECT * FROM ekko
    INTO TABLE @gt_ekko
    WHERE bukrs IN @s_bukrs
      AND ebeln IN @s_ebeln
      AND aedat IN @s_aedat.

  IF gt_ekko IS INITIAL.
    MESSAGE '데이터 없음' TYPE 'I'.
    RETURN.
  ENDIF.

  " SALV 출력
  DATA: lo_alv TYPE REF TO cl_salv_table.

  TRY.
      cl_salv_table=>factory(
        IMPORTING r_salv_table = lo_alv
        CHANGING  t_table      = gt_ekko ).
    CATCH cx_salv_msg.
  ENDTRY.

  lo_alv->get_functions( )->set_all( ).
  lo_alv->display( ).


" 실행 시 Selection Screen 화면:
" ┌──────────────────────────────────┐
" │ 회사코드:  [1000] ~ [    ] ☑ to  │
" │ 오더번호: [4500001] ~ [4500999]  │
" │ 생성일자:  [        ] ~ [      ] │
" │                          [Exec F8]│
" └──────────────────────────────────┘

" F8 누르면 SALV 결과 화면

" 핵심 포인트
" ● OBLIGATORY = 필수 입력
" ● IN 연산자로 SELECT문 적용
" ● Range Table 자동 생성
" ● 단일값/범위/제외 모두 지원
