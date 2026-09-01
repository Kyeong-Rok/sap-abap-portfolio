*&---------------------------------------------------------------------*
*& Report ZFI_AGING_REPORT
*&---------------------------------------------------------------------*
*&
*&---------------------------------------------------------------------*
REPORT ZFI_AGING_REPORT.

TYPES: BEGIN OF ty_aging,
    bukrs TYPE bsid-bukrs,
    knuur TYPE kna1-kunnr,
    name1 TYPE kna1-name1,
    belnr TYPE bsid-belnr,
    bldat TYPE bsid-bldat,
    zfddt TYPE bsid-zfbdt,
    zbd1t TYPE bsid-zbd1t,
    daysover TYPE i,
    aginggrp TYPE char10,
    dmbtr TYPE bsid-dmbtr,
    wrbtr TYPE bsid-wrbtr,
    waers TYPE bsid-waers,
    ar_owner TYPE pernr_d,
    vkorg TYPE knvv-vkorg,
    remark TYPe char50,
END OF ty_aging.

DATA: gt_aging TYPE TABLE OF ty_aging,
      gl_aging TYPE ty_aging.

DATA: gv_bukrs TYPE bsid-bukrs,
      gv_kunnr TYPE kna1-kunnr.

SELECTION-SCREEN BEGIN OF BLOCK B1 WITH FRAME TITLE text_001.
    SELECT-OPTIONS: s_bukrs FOR gv_bukrs OBLIGATORY,
                    s_kunnr FOR gv_kunnr,
                    s_aging FOR gl_aging-aginggrp.

    PARAMETERS: p_keydt TYPE sy-datum OBLIGATORY DEFAULT sy-datum,  "기준일자
                p_open AS CHECKBOX DEFAULT 'X'.
SELECTION-SCREEN END OF BLOCK B1.

START-OF-SELECTION.
    PERFORM get_data.

FORM get_data.

    " BSID: 미결 항목만 조회되는 표준 뷰 (마감된 전표는 BSAD)
    SELECT bukrs, kunnr, belnr, bldat, dmbtr, wrbtr, waers, zfbdt, zbd1t
      FROM bsid
     WHERE bukrs IN @s_bukrs
       AND kunnr IN @s_kunnr
      INTO TABLE @DATA(lt_raw).

    CHECK lt_raw IS NOT INITIAL.

    SELECT kunnr, name1
      FROM kna1
      FOR ALL ENTRIES IN @lt_raw
    WHERE kunnr = @lt_raw-kunnr
        INTO TABLE @DATA(lt_kna1).

ENDFORM.
