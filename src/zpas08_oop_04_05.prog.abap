*&---------------------------------------------------------------------*
*& Report ZPAS08_OOP_03_05
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
REPORT ZPAS08_OOP_03_05.

INCLUDE: <icon>, <color>.

TABLES ekko.

TYPES: BEGIN OF ty_result,
        bukrs TYPE ekko-bukrs,
        ebeln TYPE ekko-ebeln,
        ebelp TYPE ekpo-ebelp,
        matnr TYPE ekpo-matnr,
        menge TYPE ekpo-menge,
        netpr TYPE ekpo-netpr,
        status TYPE icon_d,
END OF ty_result.

SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE text-001.
  SELECT-OPTIONS: bukrs FOR ekko-bukrs NO-EXTENSION OBLIGATORY,
                  ebeln FOR ekko-ebeln,
                  aedat FOR ekko-aedat.
SELECTION-SCREEN END OF BLOCK b1.

DATA: gt_result TYPE TABLE OF ty_result.

INTERFACE lif_validator.
  METHODS validate
    IMPORTING is_data       TYPE ty_result
    RAISING zcx_pas08_po_error.
ENDINTERFACE.

CLASS lcl_amount_validator DEFINITION.
  PUBLIC SECTION.
    INTERFACES lif_validator.
ENDCLASS.

CLASS lcl_amount_validator IMPLEMENTATION.
  METHOD lif_validator~validate.
    IF is_data-netpr <= 0.
      RAISE EXCEPTION TYPE zcx_pas08_po_error
        EXPORTING textid =
          zcx_pas08_po_error=>amount_zero.
    ENDIF.
  ENDMETHOD.
ENDCLASS.

" === 부모 핸들러 (3강 부품 ①) ===
CLASS lcl_handler_base DEFINITION ABSTRACT.
  PUBLIC SECTION.
    METHODS on_link_click
      FOR EVENT link_click
      OF cl_salv_events_table
      IMPORTING row column.
  PROTECTED SECTION.
    METHODS call_tcode ABSTRACT
      IMPORTING is_row TYPE ty_result.
ENDCLASS.

CLASS lcl_handler_base IMPLEMENTATION.
  METHOD on_link_click.
    READ TABLE gt_result INTO DATA(ls) INDEX row.
    IF sy-subrc = 0.
      call_tcode( ls ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.


" === 자식 ① 자재용 → MM03 ===
CLASS lcl_handler_matnr DEFINITION
  INHERITING FROM lcl_handler_base.
  PROTECTED SECTION.
    METHODS call_tcode REDEFINITION.
ENDCLASS.

CLASS lcl_handler_matnr IMPLEMENTATION.
  METHOD call_tcode.
    SET PARAMETER ID 'MAT' FIELD is_row-matnr.
    CALL TRANSACTION 'MM03'
      AND SKIP FIRST SCREEN.
  ENDMETHOD.
ENDCLASS.

" === 자식 ② 오더용 → ME23N ===
CLASS lcl_handler_ebeln DEFINITION
  INHERITING FROM lcl_handler_base.
  PROTECTED SECTION.
    METHODS call_tcode REDEFINITION.
ENDCLASS.

CLASS lcl_handler_ebeln IMPLEMENTATION.
  METHOD call_tcode.
    SET PARAMETER ID 'BES' FIELD is_row-ebeln.
    CALL TRANSACTION 'ME23N'
      AND SKIP FIRST SCREEN.
  ENDMETHOD.
ENDCLASS.

START-OF-SELECTION.

SELECT k~bukrs,
       k~ebeln,
       p~ebelp,
       p~matnr,
       p~menge
  FROM ekko as k
 INNER JOIN ekpo as p ON p~ebeln = k~ebeln
 WHERE k~bukrs IN @bukrs
   AND k~ebeln IN @ebeln
   AND k~aedat IN @aedat
  ORDER BY k~bukrs, k~ebeln
  INTO TABLE @gt_result.

IF gt_result IS INITIAL.
  MESSAGE '데이터가 없습니다' TYPE 'I'.
ENDIF.

WRITE: / '조회된 행 수는', sy-dbcnt.

  DATA(lo_v)   = NEW lcl_amount_validator( ).
*  DATA(lo_log) = NEW zcl_PAS08_log_writer( ).
*
*  " 각 행 검증 (3강 부품 3개 동시 동작!)
*  LOOP AT gt_result ASSIGNING FIELD-SYMBOL(<ls>).
*    TRY.
*        " ② 인터페이스로 검증
*        lo_v->lif_validator~validate( <ls> ).
*        " 정상
*        <ls>-status = icon_green_light.
*
*      CATCH zcx_pas08_po_error INTO DATA(lo_ex).
*        " ④ 커스텀 예외 잡기
*        <ls>-status = icon_red_light.
*
*        " ③ 글로벌 로그 클래스로 기록
*        lo_log->error(
*          |오더 { <ls>-ebeln } 라인 { <ls>-ebelp } : { lo_ex->get_text( ) }| ).
*    ENDTRY.
*  ENDLOOP.

DATA: lo_alv TYPE REF TO cl_salv_table.
TRY.
  cl_salv_table=>factory(
    IMPORTING r_salv_table = lo_alv
    CHANGING t_table = gt_result ).
CATCH cx_salv_msg.
  MESSAGE 'ALV 생성실패' TYPE 'E'.
  RETURN.
ENDTRY.

DATA(lo_cols) = lo_alv->get_columns(  ).

TRY.
    " NETPR 컬럼 초록색
    DATA(lo_col) = CAST cl_salv_column_table(
      lo_cols->get_column( 'NETPR' ) ).
    lo_col->set_key( abap_false ).
    lo_col->set_color(
      VALUE #( col = col_positive ) ).

    " STATUS 컬럼 아이콘 활성화
    lo_col = CAST cl_salv_column_table(
      lo_cols->get_column( 'STATUS' ) ).
    lo_col->set_icon( abap_true ).
    lo_col->set_short_text( '상태' ).
  CATCH cx_salv_not_found.
ENDTRY.

" Hotspot (Step 5에서 드릴다운에 사용)
TRY.
    " MATNR Hotspot → MM03
    DATA(lo_m) = CAST cl_salv_column_table(
      lo_cols->get_column( 'MATNR' ) ).
    lo_m->set_cell_type(
      if_salv_c_cell_type=>hotspot ).

    " EBELN Hotspot → ME23N
    DATA(lo_e) = CAST cl_salv_column_table(
      lo_cols->get_column( 'EBELN' ) ).
    lo_e->set_cell_type(
      if_salv_c_cell_type=>hotspot ).
  CATCH cx_salv_not_found.
ENDTRY.

" === Layout 저장 활성화 ===
DATA(lo_layout) = lo_alv->get_layout( ).
lo_layout->set_key(
  VALUE #( report = sy-repid ) ).
lo_layout->set_save_restriction(
  if_salv_c_layout=>restrict_none ).
lo_layout->set_default( abap_true ).

" 모든 기능 활성화
lo_alv->get_functions( )->set_all( ).


" === 메인에서 핸들러 등록 ===
DATA(go_matnr) = NEW lcl_handler_matnr( ).
DATA(go_ebeln) = NEW lcl_handler_ebeln( ).

SET HANDLER
  go_matnr->on_link_click
  go_ebeln->on_link_click
  FOR lo_alv->get_event( ).

  lo_alv->display( ).
