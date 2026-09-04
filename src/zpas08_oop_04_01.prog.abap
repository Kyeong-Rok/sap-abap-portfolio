*&---------------------------------------------------------------------*
*& Report ZPAS08_OOP_04
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
REPORT ZPAS08_OOP_04_01.

DATA: gt_ekpo TYPE TABLE OF ekpo.

START-OF-SELECTION.
  SELECT * FROM ekpo
    INTO TABLE gt_ekpo UP TO 10 ROWS.

  DATA: lo_alv TYPE REF TO cl_salv_table.
  TRY.
      cl_salv_table=>factory(
        IMPORTING r_salv_table = lo_alv
        CHANGING  t_table      = gt_ekpo ).
    CATCH cx_salv_msg.
  ENDTRY.

  " 색상 적용
  INCLUDE <color>.
  TRY.
      DATA(lo_col) = CAST cl_salv_column_table(
        lo_alv->get_columns( )->get_column(
          'NETPR' ) ).
      lo_col->set_key( abap_false ).
      lo_col->set_color(
        VALUE #( col = col_positive ) ).
    CATCH cx_salv_not_found.
  ENDTRY.

  lo_alv->get_functions( )->set_all( ).
  lo_alv->display( ).
