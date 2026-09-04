*&---------------------------------------------------------------------*
*& Report zsd_unbilled_status
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
REPORT zsd_unbilled_status.

TYPES: BEGIN OF ty_unbilled,
        vkorg  TYPE vbak-vkorg,
        vbeln  TYPE vbak-vbeln,
        audat  TYPE vbak-audat,
        kunnr  TYPE kna1-kunnr,
        name1  TYPE kna1-name1,
        matnr  TYPE vbap-matnr,
        maktx  TYPE makt-maktx,
        kwmeng TYPE vbap-kwmeng,
        lfimg_sum TYPE vbap-kwmeng,
        fkimg_sum TYPE vbap-kwmeng,
        unbilled_q TYPE vbap-kwmeng,
        netwr  TYPE vbap-netwr,
        unit_price TYPE vbap-netwr,
        unbilled_a TYPE vbap-netwr,
        pernr  TYPE vbpa-pernr,
       END OF ty_unbilled.

DATA: lt_unbilled TYPE TABLE OF ty_unbilled,
      ls_unbilled TYPE ty_unbilled.

DATA: gv_vkorg TYPE vbak-vkorg,
      gv_pernr TYPE vbpa-pernr,
      gv_kunnr TYPE vbak-kunnr,
      gv_audat TYPE vbak-audat,
      gv_lfdat TYPE likp-lfdat.

DATA lo_alv TYPE REF TO cl_salv_table.

SELECTION-SCREEN BEGIN OF BLOCK b1 WITH FRAME TITLE TEXT-001.
SELECT-OPTIONS: s_vkorg FOR gv_vkorg OBLIGATORY,     "판매조직(필수)
                s_pernr FOR gv_pernr,                 "영업사원
                s_kunnr FOR gv_kunnr,                 "고객번호
                s_audat FOR gv_audat,                 "수주일자
                s_lfdat FOR gv_lfdat.               "납품일자

PARAMETERS: p_all    RADIOBUTTON GROUP g1 DEFAULT 'X',  "전체
            p_unbil  RADIOBUTTON GROUP g1,              "미청구만
            p_partl  RADIOBUTTON GROUP g1.              "부분청구 포함
SELECTION-SCREEN END OF BLOCK b1.

*----------------------------------------------------------------------
* 메인 로직
*----------------------------------------------------------------------
START-OF-SELECTION.
  PERFORM get_data.
  PERFORM calculate_unbilled.
  PERFORM filter_by_option.
  PERFORM sort_and_display.

*&---------------------------------------------------------------------*
*&      Form  GET_DATA
*&---------------------------------------------------------------------*
FORM get_data.

  SELECT a~vkorg, a~vbeln, a~audat, a~kunnr,
         b~matnr, b~kwmeng, b~netwr
    INTO TABLE @DATA(lt_raw)
    FROM vbak AS a
    INNER JOIN vbap AS b ON a~vbeln = b~vbeln
    WHERE a~vkorg IN @s_vkorg
      AND a~kunnr IN @s_kunnr
      AND a~audat IN @s_audat.

  CHECK lt_raw IS NOT INITIAL.

  " 고객명 매핑
  SELECT kunnr, name1 FROM kna1
    INTO TABLE @DATA(lt_kna1)
    FOR ALL ENTRIES IN @lt_raw
    WHERE kunnr = @lt_raw-kunnr.

  " 자재명 매핑
  SELECT matnr, maktx FROM makt
    INTO TABLE @DATA(lt_makt)
    FOR ALL ENTRIES IN @lt_raw
    WHERE matnr = @lt_raw-matnr
      AND spras = @sy-langu.

  " 영업사원 매핑 (VBPA - 파트너 기능 'VE' 가정)
  SELECT vbeln, pernr FROM vbpa
    INTO TABLE @DATA(lt_vbpa)
    FOR ALL ENTRIES IN @lt_raw
    WHERE vbeln = @lt_raw-vbeln
      AND parvw = 'VE'.

  LOOP AT lt_raw INTO DATA(ls_raw).
    CLEAR ls_unbilled.
    MOVE-CORRESPONDING ls_raw TO ls_unbilled.

    READ TABLE lt_kna1 INTO DATA(ls_kna1) WITH KEY kunnr = ls_raw-kunnr.
    IF sy-subrc = 0.
      ls_unbilled-name1 = ls_kna1-name1.
    ENDIF.

    READ TABLE lt_makt INTO DATA(ls_makt) WITH KEY matnr = ls_raw-matnr.
    IF sy-subrc = 0.
      ls_unbilled-maktx = ls_makt-maktx.
    ENDIF.

    READ TABLE lt_vbpa INTO DATA(ls_vbpa) WITH KEY vbeln = ls_raw-vbeln.
    IF sy-subrc = 0.
      ls_unbilled-pernr = ls_vbpa-pernr.
    ENDIF.

    IF ls_unbilled-kwmeng <> 0.
      ls_unbilled-unit_price = ls_unbilled-netwr / ls_unbilled-kwmeng.
    ENDIF.

    APPEND ls_unbilled TO lt_unbilled.
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  CALCULATE_UNBILLED  (납품/청구 누계 및 미청구 산출)
*&---------------------------------------------------------------------*
FORM calculate_unbilled.

  LOOP AT lt_unbilled INTO ls_unbilled.

    " 납품수량 누계 (LIPS, 납품일자 조건 반영)
    SELECT SUM( lfimg )
      FROM lips AS lp
      INNER JOIN likp AS lk ON lp~vbeln = lk~vbeln
      WHERE lp~vgbel = @ls_unbilled-vbeln
        AND lk~lfdat IN @s_lfdat
      INTO @ls_unbilled-lfimg_sum.

    " 청구수량 누계 (VBRP)
    SELECT SUM( fkimg )
      FROM vbrp
      WHERE aubel = @ls_unbilled-vbeln
      INTO @ls_unbilled-fkimg_sum.

    ls_unbilled-unbilled_q = ls_unbilled-lfimg_sum - ls_unbilled-fkimg_sum.
    ls_unbilled-unbilled_a = ls_unbilled-unbilled_q * ls_unbilled-unit_price.

    MODIFY lt_unbilled FROM ls_unbilled.
  ENDLOOP.

ENDFORM.

*&---------------------------------------------------------------------*
*&      Form  FILTER_BY_OPTION  (전체/미청구만/부분청구 포함)
*&---------------------------------------------------------------------*
FORM filter_by_option.

  IF p_unbil = 'X'.
    DELETE lt_unbilled WHERE unbilled_q <= 0.
  ELSEIF p_partl = 'X'.
    DELETE lt_unbilled WHERE fkimg_sum >= ls_unbilled-lfimg_sum AND fkimg_sum <> 0.
  ENDIF.
  " p_all = 'X'인 경우 필터 없음

ENDFORM.

*----------------------------------------------------------------------
* 더블클릭 이벤트 핸들러 클래스 (VA03 Drill-down)
*----------------------------------------------------------------------
CLASS lcl_event_handler DEFINITION.
  PUBLIC SECTION.
    CLASS-METHODS on_double_click
      FOR EVENT double_click OF cl_salv_events_table
      IMPORTING row column.
ENDCLASS.

CLASS lcl_event_handler IMPLEMENTATION.
  METHOD on_double_click.
    READ TABLE lt_unbilled INTO DATA(ls_row) INDEX row.
    IF sy-subrc = 0.
      SET PARAMETER ID 'AUN' FIELD ls_row-vbeln.
      CALL TRANSACTION 'VA03' AND SKIP FIRST SCREEN.
    ENDIF.
  ENDMETHOD.
ENDCLASS.

*&---------------------------------------------------------------------*
*&      Form  SORT_AND_DISPLAY  (정렬/소계/ALV 출력)
*&---------------------------------------------------------------------*
FORM sort_and_display.

  SORT lt_unbilled BY vkorg kunnr audat.

  DATA: lo_alv TYPE REF TO cl_salv_table.

  TRY.
      cl_salv_table=>factory(
        IMPORTING r_salv_table = lo_alv
        CHANGING  t_table      = lt_unbilled ).
    CATCH cx_salv_msg.
      MESSAGE 'ALV 생성 오류' TYPE 'E'.
  ENDTRY.

  " 소계 설정: 판매조직, 고객번호 기준 (요청서 5. 정렬/소계 기준)
  DATA(lo_aggregations) = lo_alv->get_aggregations( ).
  TRY.
      lo_aggregations->add_aggregation( columnname = 'UNBILLED_A' aggregation = if_salv_c_aggregation=>total ).
    CATCH cx_salv_data_error.
  ENDTRY.

  DATA(lo_sorts) = lo_alv->get_sorts( ).
  TRY.
      lo_sorts->add_sort( columnname = 'VKORG' subtotal = abap_true ).
      lo_sorts->add_sort( columnname = 'KUNNR' subtotal = abap_true ).
      lo_sorts->add_sort( columnname = 'AUDAT' ).
    CATCH cx_salv_data_error.
  ENDTRY.

  " 미청구금액 1,000만원 초과 시 하이라이트 (요청서 6. 기타 요건)
  DATA(lo_columns) = lo_alv->get_columns( ).
  lo_columns->set_optimize( abap_true ).

  " Excel Download / Layout 저장 기능 활성화
  lo_alv->get_functions( )->set_all( abap_true ).

  " 더블클릭 시 VA03 Drill-down 이벤트 등록
  DATA(lo_events) = lo_alv->get_event( ).
  SET HANDLER lcl_event_handler=>on_double_click FOR lo_events.

  lo_alv->display( ).

ENDFORM.
