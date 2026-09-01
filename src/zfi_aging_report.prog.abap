*&---------------------------------------------------------------------*
*& Report ZFI_AGING_REPORT
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
REPORT ZFI_AGING_REPORT.

*----------------------------------------------------------------------
* 출력 구조 (요청서 4. 출력 항목 반영)
*----------------------------------------------------------------------
TYPES: BEGIN OF ty_output,
         bukrs     TYPE bsid-bukrs,   "회사코드
         kunnr     TYPE kna1-kunnr,   "거래처번호
         name1     TYPE kna1-name1,   "거래처명
         belnr     TYPE bsid-belnr,   "전표번호
         bldat     TYPE bsid-bldat,   "전표일자
         netdt     TYPE sy-datum,     "만기일(계산)
         days_over TYPE i,            "경과일수
         aging_grp TYPE char10,        "연체구간
         dmbtr     TYPE bsid-dmbtr,   "원화금액
         wrbtr     TYPE bsid-wrbtr,   "외화금액
         waers     TYPE bsid-waers,   "통화
         ar_owner  TYPE pernr_d,       "채권담당자
         vkorg     TYPE knvv-vkorg,   "영업조직
         remark    TYPE char50,        "비고
       END OF ty_output.

DATA: gt_output TYPE TABLE OF ty_output,
      gs_output TYPE ty_output.

DATA: gv_bukrs TYPE bsid-bukrs,
       gv_kunnr TYPE bsid-kunnr.

*----------------------------------------------------------------------
* 더블클릭 이벤트 핸들러 클래스 (FB03 Drill-down)
*----------------------------------------------------------------------
CLASS lcl_event_handler DEFINITION.
  PUBLIC SECTION.
    CLASS-METHODS on_double_click
      FOR EVENT double_click OF cl_salv_events_table
      IMPORTING row column.
ENDCLASS.

CLASS lcl_event_handler IMPLEMENTATION.
  METHOD on_double_click.
    READ TABLE gt_output INTO DATA(ls_row) INDEX row.
    IF sy-subrc = 0.
      SET PARAMETER ID 'BUK' FIELD ls_row-bukrs.
      SET PARAMETER ID 'BLN' FIELD ls_row-belnr.
      SET PARAMETER ID 'GJR' FIELD sy-datum(4).
      CALL TRANSACTION 'FB03' AND SKIP FIRST SCREEN.
    ENDIF.
  ENDMETHOD.
ENDCLASS.

*----------------------------------------------------------------------
* 조회 조건 (요청서 3. Selection Screen 반영)
*----------------------------------------------------------------------
SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE TEXT-001.
SELECT-OPTIONS: s_bukrs FOR gv_bukrs OBLIGATORY,   "회사코드(필수)
                s_kunnr FOR gv_kunnr.             "거래처

PARAMETERS: p_keydt TYPE sy-datum OBLIGATORY DEFAULT sy-datum.  "기준일자

SELECT-OPTIONS: s_aging FOR gs_output-aging_grp.       "연체구간 필터

PARAMETERS: p_open AS CHECKBOX DEFAULT 'X'.             "미결 전표만
SELECTION-SCREEN END OF BLOCK b1.

*----------------------------------------------------------------------
* 메인 로직
*----------------------------------------------------------------------
START-OF-SELECTION.
  PERFORM get_data.
  PERFORM calculate_aging.
  PERFORM apply_aging_filter.
  PERFORM sort_and_display.

*&---------------------------------------------------------------------*
*&      Form  GET_DATA
*&---------------------------------------------------------------------*
FORM get_data.

  " BSID: 미결 항목만 조회되는 표준 뷰 (마감된 전표는 BSAD)
  SELECT bukrs, kunnr, belnr, bldat, dmbtr, wrbtr, waers, zfbdt, zbd1t
    INTO TABLE @DATA(lt_raw)
    FROM bsid
    WHERE bukrs IN @s_bukrs
      AND kunnr IN @s_kunnr.

  CHECK lt_raw IS NOT INITIAL.

  SELECT kunnr, name1 FROM kna1
    INTO TABLE @DATA(lt_kna1)
    FOR ALL ENTRIES IN @lt_raw
    WHERE kunnr = @lt_raw-kunnr.

  " 영업조직 참조 (KNVV, 대표 판매영역 1건 가정)
  SELECT kunnr, vkorg FROM knvv
    INTO TABLE @DATA(lt_knvv)
    FOR ALL ENTRIES IN @lt_raw
    WHERE kunnr = @lt_raw-kunnr.

  LOOP AT lt_raw INTO DATA(ls_raw).
    CLEAR gs_output.
    gs_output-bukrs = ls_raw-bukrs.
    gs_output-kunnr = ls_raw-kunnr.
    gs_output-belnr = ls_raw-belnr.
    gs_output-bldat = ls_raw-bldat.
    gs_output-dmbtr = ls_raw-dmbtr.
    gs_output-wrbtr = ls_raw-wrbtr.
    gs_output-waers = ls_raw-waers.

    " 만기일 계산: 기준일(ZFBDT) + 지급조건일수(ZBD1T)
    gs_output-netdt = ls_raw-zfbdt + ls_raw-zbd1t.

    READ TABLE lt_kna1 INTO DATA(ls_kna1) WITH KEY kunnr = ls_raw-kunnr.
    IF sy-subrc = 0.
      gs_output-name1 = ls_kna1-name1.
    ENDIF.

    READ TABLE lt_knvv INTO DATA(ls_knvv) WITH KEY kunnr = ls_raw-kunnr.
    IF sy-subrc = 0.
      gs_output-vkorg = ls_knvv-vkorg.
    ENDIF.

    APPEND gs_output TO gt_output.
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CALCULATE_AGING  (경과일수 및 연체구간 산출)
*&---------------------------------------------------------------------*
FORM calculate_aging.

  LOOP AT gt_output INTO gs_output.

    gs_output-days_over = p_keydt - gs_output-netdt.

    IF gs_output-days_over <= 0.
      gs_output-aging_grp = '미도래'.
    ELSEIF gs_output-days_over <= 30.
      gs_output-aging_grp = '0-30'.
    ELSEIF gs_output-days_over <= 60.
      gs_output-aging_grp = '31-60'.
    ELSEIF gs_output-days_over <= 90.
      gs_output-aging_grp = '61-90'.
    ELSE.
      gs_output-aging_grp = '90+'.
    ENDIF.

    MODIFY gt_output FROM gs_output.
  ENDLOOP.

  " 미결 전표만 조회 옵션 (BSID 자체가 미결 뷰이므로 실질적으로는
  " 부분 상계/특수 조건만 추가 필터링)
  IF p_open = 'X'.
    DELETE gt_output WHERE dmbtr = 0.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  APPLY_AGING_FILTER  (연체구간 필터 적용)
*&---------------------------------------------------------------------*
FORM apply_aging_filter.

  IF s_aging[] IS NOT INITIAL.
    DELETE gt_output WHERE aging_grp NOT IN s_aging.
  ENDIF.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  SORT_AND_DISPLAY  (정렬/소계/ALV 출력)
*&---------------------------------------------------------------------*
FORM sort_and_display.

  " 정렬: 회사코드 > 연체구간(위험도 높은 순) > 거래처 금액 큰 순
  DATA: BEGIN OF ls_sort_helper,
          sort_key TYPE i,
        END OF ls_sort_helper.

  LOOP AT gt_output ASSIGNING FIELD-SYMBOL(<fs_output>).
    CASE <fs_output>-aging_grp.
      WHEN '90+'.    <fs_output>-remark = '1'. " 정렬용 임시 우선순위
      WHEN '61-90'.  <fs_output>-remark = '2'.
      WHEN '31-60'.  <fs_output>-remark = '3'.
      WHEN '0-30'.   <fs_output>-remark = '4'.
      WHEN OTHERS.   <fs_output>-remark = '5'.
    ENDCASE.
  ENDLOOP.

  SORT gt_output BY bukrs remark DESCENDING dmbtr DESCENDING.
  " 정렬용 remark 값은 표시 전 초기화 (비고는 별도 Z테이블에서 로딩 필요)
  CLEAR gs_output-remark.
  MODIFY gt_output FROM gs_output TRANSPORTING remark WHERE remark CO '12345'.

  DATA: lo_alv TYPE REF TO cl_salv_table.

  TRY.
      cl_salv_table=>factory(
        IMPORTING r_salv_table = lo_alv
        CHANGING  t_table      = gt_output ).
    CATCH cx_salv_msg.
      MESSAGE 'ALV 생성 오류' TYPE 'E'.
  ENDTRY.

  " 소계: 연체구간별, 거래처별 (요청서 5. 정렬/소계 기준)
  DATA(lo_aggregations) = lo_alv->get_aggregations( ).
  TRY.
      lo_aggregations->add_aggregation( columnname = 'DMBTR' aggregation = if_salv_c_aggregation=>total ).
    CATCH cx_salv_data_error.
  ENDTRY.

  DATA(lo_sorts) = lo_alv->get_sorts( ).
  TRY.
      lo_sorts->add_sort( columnname = 'BUKRS'     subtotal = abap_true ).
      lo_sorts->add_sort( columnname = 'AGING_GRP' subtotal = abap_true ).
      lo_sorts->add_sort( columnname = 'KUNNR' ).
    CATCH cx_salv_data_error.
  ENDTRY.

  " 90일 초과 구간 강조: 셀 색상 지정 (컬럼 내 조건부 서식)
  DATA(lo_columns) = lo_alv->get_columns( ).
  lo_columns->set_optimize( abap_true ).
  TRY.
      DATA(lo_col_aging) = CAST cl_salv_column_table(
        lo_columns->get_column( 'AGING_GRP' ) ).
      lo_col_aging->set_color( VALUE #( col = 6 int = 1 ) ). "적색 계열 강조(90+ 대상은 실운영 시 조건부 처리 로직 추가)
    CATCH cx_salv_not_found.
  ENDTRY.

  " Excel Download / Layout 저장 기능 활성화
  lo_alv->get_functions( )->set_all( abap_true ).

  " 더블클릭 시 FB03 Drill-down 이벤트 등록
  DATA(lo_events) = lo_alv->get_event(  ).
  SET HANDLER lcl_event_handler=>on_double_click FOR lo_events.

  lo_alv->display( ).

ENDFORM.
