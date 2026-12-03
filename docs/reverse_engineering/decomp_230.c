
void FUN_14009ee90(longlong param_1,undefined4 param_2,WPARAM param_3)

{
  undefined1 uVar1;
  char cVar2;
  int iVar3;
  DWORD DVar4;
  undefined4 uVar5;
  undefined4 uVar6;
  WPARAM *pWVar7;
  undefined8 uVar8;
  WPARAM *pWVar9;
  undefined8 *puVar10;
  longlong lVar11;
  undefined8 uVar12;
  undefined8 *puVar13;
  longlong *plVar14;
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> *pCVar15;
  ulonglong uVar16;
  uint uVar17;
  WPARAM *pWVar18;
  undefined1 local_res10 [16];
  WPARAM *local_res20;
  wchar_t *in_stack_fffffffffffff798;
  wchar_t *pwVar19;
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> local_848 [8];
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> local_840 [8];
  undefined8 local_838;
  CStringT<wchar_t,class_StrTraitMFC_DLL<wchar_t,class_ATL::ChTraitsCRT<wchar_t>_>_> local_830 [8];
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> local_828 [8];
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> local_820 [8];
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> local_818 [8];
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> local_810 [8];
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> local_808 [8];
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> local_800 [8];
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> local_7f8 [16];
  CDialog local_7e8 [1984];
  
  uVar5 = (undefined4)((ulonglong)in_stack_fffffffffffff798 >> 0x20);
  switch(param_2) {
  case 6:
    FUN_140012130(local_808,*(undefined4 *)(*(longlong *)(param_1 + 0x1210) + 0x5cc));
    ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
    ~CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>(local_808);
    FUN_14005a1d0(param_3,0,0);
    FUN_14005a380(param_3,0,0);
    *(undefined1 *)(param_3 + 0xd4) = 1;
    cVar2 = FUN_14005a190(param_3);
    if (cVar2 == '\0') {
      FUN_14005a000(param_3,*(undefined4 *)(*(longlong *)(param_1 + 0x1210) + 0x5cc));
    }
    FUN_14009fb90(param_1);
    if (*(HWND *)(param_1 + 0x58) != (HWND)0x0) {
      PostMessageW(*(HWND *)(param_1 + 0x58),*(UINT *)(param_1 + 0x60),param_3,0);
    }
    break;
  default:
    if (*(int *)(param_1 + 0x374) != 1) {
      return;
    }
    switch(param_2) {
    case 4:
      FUN_140076750(param_1 + 0x208);
      if (*(char *)(param_1 + 0x369) != '\0') {
        lVar11 = FUN_1400921e0(*(undefined8 *)(param_1 + 0x1208));
        uVar8 = *(undefined8 *)(lVar11 + 0x608);
        iVar3 = FUN_140050fa0(uVar8);
        if (*(int *)(param_1 + 0x36c) == iVar3) {
          if (*(char *)(param_1 + 0x369) != '\0') {
            KillTimer(*(HWND *)(*(longlong *)(param_1 + 0x378) + 0x40),5);
            *(undefined1 *)(param_1 + 0x369) = 0;
          }
          cVar2 = FUN_14005a3b0(*(undefined8 *)(param_1 + 0x360),0,0);
          if (cVar2 != '\0') {
            FUN_140088e00(*(undefined8 *)(param_1 + 0x378));
            FUN_14009fb90(param_1);
          }
          lVar11 = FUN_1400921e0(*(undefined8 *)(param_1 + 0x1208));
          uVar5 = FUN_140050f90(*(undefined8 *)(lVar11 + 0x608));
          FUN_14008d7f0(*(undefined8 *)(param_1 + 0x318),uVar5);
          uVar5 = FUN_140050f80(uVar8);
          *(undefined4 *)(param_1 + 0x334) = uVar5;
          FUN_1400a0840(param_1,0);
          if (*(DWORD *)(param_1 + 0x18) != 0) {
            PostThreadMessageW(*(DWORD *)(param_1 + 0x18),0x8023,1,0);
          }
        }
      }
      *(undefined4 *)(param_1 + 0x18) = 0;
      break;
    case 7:
      FUN_14009d830(param_1);
      break;
    case 0x15:
      if (*(WPARAM *)(param_1 + 0x328) == param_3) {
        FUN_14009c090(param_1);
      }
      break;
    case 0x18:
      iVar3 = FUN_140050c50(*(undefined8 *)(*(longlong *)(param_1 + 0x1210) + 0x608));
      if (*(int *)(param_1 + 0x334) != iVar3) {
        uVar5 = FUN_140050c50(*(undefined8 *)(*(longlong *)(param_1 + 0x1210) + 0x608));
        *(undefined4 *)(param_1 + 0x334) = uVar5;
        FUN_1400a0840(param_1,0);
      }
      break;
    case 0x1e:
      uVar8 = *(undefined8 *)(*(longlong *)(param_1 + 0x1210) + 0x608);
      iVar3 = FUN_140050d30(uVar8);
      if (iVar3 == *(int *)(param_1 + 0x88)) {
        *(undefined1 *)(param_1 + 0xc0) = 1;
        DVar4 = GetTickCount();
        *(DWORD *)(param_1 + 0xcc) = DVar4;
        cVar2 = FUN_140050d10(uVar8);
        uVar17 = FUN_140050d20(uVar8);
        if (cVar2 == '\0') {
          FUN_14002d4b0(*(longlong *)(param_1 + 0x378) + 0x2040,0,1);
          if (uVar17 < *(uint *)(param_1 + 0xc4)) {
            if (*(uint *)(param_1 + 200) < uVar17) {
              FUN_140098a30(param_1,uVar17,param_3);
            }
          }
          else {
            *(undefined4 *)(param_1 + 0xa4) = *(undefined4 *)(param_1 + 0xa0);
          }
        }
        else {
          uVar16 = (ulonglong)*(int *)(param_1 + 0xa4);
          if ((*(int *)(param_1 + 0xa4) != *(int *)(param_1 + 0xa0)) &&
             (*(uint *)(*(longlong *)(param_1 + 0x98) + 8 + uVar16 * 0xc) <= uVar17)) {
            do {
              iVar3 = (int)uVar16;
              if (iVar3 == *(int *)(param_1 + 0xa0)) {
                return;
              }
              uVar16 = (ulonglong)(iVar3 + 1U);
              if (iVar3 + 1U == *(uint *)(param_1 + 0xb4)) {
                uVar16 = 0;
              }
              *(int *)(param_1 + 0xa4) = (int)uVar16;
              lVar11 = *(longlong *)(param_1 + 0x98) + (longlong)iVar3 * 0xc;
              if (lVar11 == 0) {
                return;
              }
            } while (*(uint *)(lVar11 + 8) != uVar17);
            *(uint *)(param_1 + 200) = uVar17;
          }
        }
      }
      else {
        FUN_140050d30(uVar8);
      }
      break;
    case 0x24:
      FUN_14009ff40(param_1,DAT_140168598,0x140000001,0,0xffffffff);
      FUN_14005a3b0(param_3,1);
      FUN_14005a380(param_3,1,0);
      FUN_14009fb90(param_1);
      if (*(char *)(param_1 + 0x369) != '\0') {
        KillTimer(*(HWND *)(*(longlong *)(param_1 + 0x378) + 0x40),5);
        *(undefined1 *)(param_1 + 0x369) = 0;
      }
      FUN_140088e00(*(undefined8 *)(param_1 + 0x378));
      lVar11 = *(longlong *)(*(longlong *)(param_1 + 0x1210) + 0x608);
      FUN_140050e00();
      ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
      CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>
                ((CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> *)
                 &local_838);
      uVar8 = FUN_140013840(*(undefined4 *)(*(longlong *)(lVar11 + 0x10) + 0x40));
      uVar5 = FUN_140050e00();
      uVar12 = FUN_140013840(uVar5);
      ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::Format
                ((CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> *)
                 &local_838,
                 L"This system is licensed for %s use. The client system %%s is licensed for %s use."
                 ,uVar12,uVar8);
      plVar14 = (longlong *)(*(longlong *)(param_1 + 0x378) + 0x7e8);
      (**(code **)(*plVar14 + 8))
                (plVar14,3,L"Incompatible Input Director Licenses",local_838,
                 *(undefined4 *)(*(longlong *)(param_1 + 0x1210) + 0x5cc));
      pCVar15 = (CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> *)&local_838
      ;
      goto LAB_14009fad6;
    }
    break;
  case 0x17:
    FUN_14005a1d0(param_3,1,0x140000001);
    FUN_14005a380(param_3,1,0);
    FUN_140088e00(*(undefined8 *)(param_1 + 0x378));
    FUN_14009fb90(param_1);
    puVar10 = (undefined8 *)FUN_14005a080(param_3,local_820);
    pwVar19 = (wchar_t *)*puVar10;
    cVar2 = FUN_1400260e0(&DAT_14017a030,4);
    if (cVar2 == '\0') {
      DVar4 = GetTickCount();
      pCVar15 = (CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> *)
                (param_1 + 0x128);
      if ((*(int *)(*(longlong *)pCVar15 + -0x10) == 0) ||
         (*(int *)(param_1 + 0x118) + 30000U <= DVar4)) {
        *(DWORD *)(param_1 + 0x118) = DVar4;
        ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::operator=
                  (pCVar15,pwVar19);
        puVar10 = (undefined8 *)(*(longlong *)(param_1 + 0x378) + 0x7e8);
        (**(code **)*puVar10)
                  (puVar10,3,L"Client system isn\'t available",
                   L"The client %s is no longer available and will be skipped.",pwVar19);
      }
      else {
        iVar3 = ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::Find
                          (pCVar15,pwVar19,0);
        if (iVar3 == -1) {
          ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
          CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>(local_848);
          ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::Format
                    (local_848,L"%s, %s",*(undefined8 *)pCVar15,pwVar19);
          ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::operator=
                    (pCVar15,(CStringT<wchar_t,class_StrTraitMFC_DLL<wchar_t,class_ATL::ChTraitsCRT<wchar_t>_>_>
                              *)local_848);
          puVar10 = (undefined8 *)(*(longlong *)(param_1 + 0x378) + 0x7e8);
          (**(code **)*puVar10)
                    (puVar10,3,L"Client systems are no longer available",L"%s are unavailable.",
                     *(undefined8 *)pCVar15);
          ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
          ~CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>(local_848);
        }
      }
    }
    ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
    ~CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>(local_820);
    if ((*(int *)(param_1 + 0x374) == 1) && (*(WPARAM *)(param_1 + 0x328) == param_3)) {
      FUN_14009ff40(param_1,DAT_140168598,1,0,0xffffffff);
    }
    FUN_14005a390(param_3);
    lVar11 = **(longlong **)(param_1 + 0x1220);
    uVar5 = FUN_14005a0d0(param_3);
    cVar2 = (**(code **)(lVar11 + 0x18))(*(undefined8 *)(param_1 + 0x1220),uVar5);
    if (cVar2 != '\0') {
      FUN_1400977e0(param_1);
    }
    FUN_14009c090(param_1);
    if (*(int *)(param_1 + 0x374) == 2) {
      FUN_14009eac0(param_1,param_3);
    }
    break;
  case 0x19:
    if (*(int *)(param_1 + 0x374) == 1) {
      FUN_14009ff40(param_1,DAT_140168598,0x140000001,0,0xffffffff);
    }
    FUN_14005a3b0(param_3,1);
    FUN_14005a380(param_3,1,0);
    FUN_14009fb90(param_1);
    if (*(char *)(param_1 + 0x369) != '\0') {
      KillTimer(*(HWND *)(*(longlong *)(param_1 + 0x378) + 0x40),5);
      *(undefined1 *)(param_1 + 0x369) = 0;
    }
    FUN_140088e00(*(undefined8 *)(param_1 + 0x378));
    FUN_14000d870(param_3 + 0x198);
    FUN_1400510a0(*(undefined8 *)(*(longlong *)(param_1 + 0x1210) + 0x608));
    uVar8 = *(undefined8 *)(param_3 + 0x160);
    uVar5 = FUN_1400510a0(*(undefined8 *)(*(longlong *)(param_1 + 0x1210) + 0x608));
    uVar6 = FUN_14000d870(param_3 + 0x198);
    FUN_14000d4a0(local_830,uVar6,uVar5,uVar8,&local_res20,local_res10);
    uVar8 = ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
            CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>
                      (local_828,local_830);
    FUN_140071370(local_7e8,uVar8,(ulonglong)local_res20 & 0xff,local_res10[0],0);
    CDialog::DoModal(local_7e8);
    FUN_1400715b0(local_7e8);
    pCVar15 = (CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> *)local_830;
    goto LAB_14009fad6;
  case 0x1b:
    if (((*(char *)(param_3 + 9) == '\0') || (*(char *)(param_3 + 0x158) != '\0')) ||
       (iVar3 = FUN_14005a070(param_3), iVar3 != 0)) {
      puVar10 = (undefined8 *)FUN_14005a080(param_3,local_818);
      pwVar19 = (wchar_t *)*puVar10;
      cVar2 = FUN_1400260e0(&DAT_14017a030,3);
      if (cVar2 == '\0') {
        DVar4 = GetTickCount();
        pCVar15 = (CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> *)
                  (param_1 + 0x120);
        if ((*(int *)(*(longlong *)pCVar15 + -0x10) == 0) ||
           (*(int *)(param_1 + 0x114) + 30000U <= DVar4)) {
          *(DWORD *)(param_1 + 0x114) = DVar4;
          ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::operator=
                    (pCVar15,pwVar19);
          puVar10 = (undefined8 *)(*(longlong *)(param_1 + 0x378) + 0x7e8);
          (**(code **)*puVar10)
                    (puVar10,3,L"Client system is now available",L"The client %s is now available.",
                     pwVar19);
          in_stack_fffffffffffff798 = pwVar19;
        }
        else {
          iVar3 = ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::Find
                            (pCVar15,pwVar19,0);
          if (iVar3 == -1) {
            ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
            CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>(local_840);
            ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::Format
                      (local_840,L"%s, %s",*(undefined8 *)pCVar15,pwVar19);
            ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::operator=
                      (pCVar15,(CStringT<wchar_t,class_StrTraitMFC_DLL<wchar_t,class_ATL::ChTraitsCRT<wchar_t>_>_>
                                *)local_840);
            puVar10 = (undefined8 *)(*(longlong *)(param_1 + 0x378) + 0x7e8);
            in_stack_fffffffffffff798 = *(wchar_t **)pCVar15;
            (**(code **)*puVar10)
                      (puVar10,3,L"Client systems are now available",L"%s are available.",
                       in_stack_fffffffffffff798);
            ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
            ~CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>(local_840);
          }
        }
      }
      ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
      ~CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>(local_818);
      FUN_140012130(local_810,*(undefined4 *)(*(longlong *)(param_1 + 0x1210) + 0x5cc));
      FUN_14005a070(param_3);
      ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
      ~CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>(local_810);
    }
    if (*(char *)(param_3 + 0xd4) == '\0') {
      FUN_14005a1d0(param_3,0,0);
      FUN_14005a380(param_3,0,0);
      *(undefined1 *)(param_3 + 0xd4) = 1;
      cVar2 = FUN_14005a190(param_3);
      if (cVar2 == '\0') {
        FUN_14005a000(param_3,*(undefined4 *)(*(longlong *)(param_1 + 0x1210) + 0x5cc));
      }
      FUN_14009fb90(param_1);
      FUN_140088e00(*(undefined8 *)(param_1 + 0x378));
      FUN_1400a0840(param_1,param_3);
      cVar2 = FUN_140099790(param_1);
      pWVar18 = (WPARAM *)0x0;
      if (cVar2 == '\0') {
        pWVar7 = operator_new(0x10);
        pWVar9 = pWVar18;
        local_res20 = pWVar7;
        if (pWVar7 != (WPARAM *)0x0) {
          uVar1 = *(undefined1 *)(param_1 + 800);
          FUN_140015000(pWVar7);
          *pWVar7 = (WPARAM)CBJobItemChangeScrSaver::vftable;
          *(undefined1 *)(pWVar7 + 1) = uVar1;
          pWVar9 = pWVar7;
        }
        uVar8 = FUN_140088c20(*(undefined8 *)(param_1 + 0x378));
        FUN_140016930(uVar8,param_3,pWVar9,0,
                      (ulonglong)in_stack_fffffffffffff798 & 0xffffffff00000000);
      }
      if (*(int *)(param_1 + 0x374) == 2) {
        lVar11 = *(longlong *)(param_1 + 0x348);
        pWVar9 = pWVar18;
        pWVar7 = pWVar18;
        if (0 < lVar11) {
          do {
            if (((longlong)pWVar9 < 0) || (lVar11 <= (longlong)pWVar9)) goto LAB_14009faf3;
            if (**(WPARAM **)(*(longlong *)(param_1 + 0x340) + (longlong)pWVar9 * 8) == param_3) {
              return;
            }
            uVar17 = (int)pWVar7 + 1;
            lVar11 = *(longlong *)(param_1 + 0x348);
            pWVar9 = (WPARAM *)((longlong)pWVar9 + 1);
            pWVar7 = (WPARAM *)(ulonglong)uVar17;
          } while ((int)uVar17 < lVar11);
        }
        local_res20 = operator_new(0x738);
        pWVar9 = pWVar18;
        if (local_res20 != (WPARAM *)0x0) {
          pWVar9 = (WPARAM *)FUN_14004b570(local_res20);
        }
        iVar3 = FUN_14005a0d0(param_3);
        if ((iVar3 == 0) ||
           (iVar3 = FUN_14004b6e0(pWVar9,iVar3,*(undefined4 *)(param_3 + 0xd0),DAT_14017a72c,
                                  param_3 + 0x168,param_3 + 0x198,0), iVar3 != 0)) {
          if (pWVar9 != (WPARAM *)0x0) {
            (**(code **)*pWVar9)(pWVar9,1);
          }
        }
        else {
          local_res20 = operator_new(0x10);
          if (local_res20 != (WPARAM *)0x0) {
            *local_res20 = param_3;
            local_res20[1] = (WPARAM)pWVar9;
            pWVar18 = local_res20;
          }
          lVar11 = *(longlong *)(param_1 + 0x348);
          if (lVar11 < 0) {
LAB_14009faf3:
                    /* WARNING: Subroutine does not return */
            AfxThrowInvalidArgException();
          }
          FUN_14009ca70(param_1 + 0x338,lVar11 + 1,0xffffffffffffffff);
          *(WPARAM **)(*(longlong *)(param_1 + 0x340) + lVar11 * 8) = pWVar18;
        }
      }
    }
    break;
  case 0x1d:
    FUN_140012130(local_800,*(undefined4 *)(*(longlong *)(param_1 + 0x1210) + 0x5cc));
    pCVar15 = local_800;
    goto LAB_14009fad6;
  case 0x20:
    FUN_140099550(param_1);
    break;
  case 0x25:
    FUN_1400985e0(param_1);
    break;
  case 0x27:
    FUN_140050f70(*(undefined8 *)(*(longlong *)(param_1 + 0x1210) + 0x608));
    FUN_14009ff40(param_1,DAT_140168598,1,0,CONCAT44(uVar5,0xffffffff));
    puVar10 = (undefined8 *)FUN_14005a080(param_3,local_7f8,DAT_14017a040);
    puVar13 = (undefined8 *)(*(longlong *)(param_1 + 0x378) + 0x7e8);
    (**(code **)*puVar13)
              (puVar13,3,L"System Unavailable",
               L"The system %s is being actively used and cannot be controlled at this time.",
               *puVar10);
    pCVar15 = local_7f8;
LAB_14009fad6:
    ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
    ~CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>(pCVar15);
    break;
  case 0x2e:
    if ((*(int *)(param_1 + 0x374) == 1) && (param_3 == *(WPARAM *)(param_1 + 0x328))) {
      FUN_14009ff40(param_1,DAT_140168598,0x140000001,0,0xffffffff);
    }
  }
  return;
}

