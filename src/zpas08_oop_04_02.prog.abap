*&---------------------------------------------------------------------*
*& Report ZPAS08_OOP_04_02
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
REPORT ZPAS08_OOP_04_02.

TYPES: BEGIN OF ty_row,
         ebeln  TYPE ekpo-ebeln,
         ebelp  TYPE ekpo-ebelp,
         matnr  TYPE ekpo-matnr,
         netpr  TYPE ekpo-netpr,
         status TYPE icon_d,
       END OF ty_row.

DATA: gt_data TYPE TABLE OF ty_row.

INCLUDE <icon>.

START-OF-SELECTION.
  " 데이터 + 검증
  SELECT ebeln, ebelp, matnr, netpr
    FROM ekpo
    INTO CORRESPONDING FIELDS OF TABLE @gt_data
    UP TO 5 ROWS.

  LOOP AT gt_data ASSIGNING FIELD-SYMBOL(<ls>).
    IF <ls>-netpr > 0.
      <ls>-status = icon_green_light.
    ELSE.
      <ls>-status = icon_red_light.
    ENDIF.
  ENDLOOP.

    DATA: lo_alv TYPE REF TO cl_salv_table.
  TRY.
      cl_salv_table=>factory(
        IMPORTING r_salv_table = lo_alv
        CHANGING  t_table      = gt_data ).
    CATCH cx_salv_msg.
  ENDTRY.

  " STATUS 컬럼에 아이콘 활성화
  TRY.
      DATA(lo_col) = CAST cl_salv_column_table(
        lo_alv->get_columns( )->get_column(
          'STATUS' ) ).
      lo_col->set_icon( abap_true ).
      lo_col->set_short_text( '상태' ).
    CATCH cx_salv_not_found.
  ENDTRY.

  lo_alv->get_functions( )->set_all( ).
  lo_alv->display( ).
