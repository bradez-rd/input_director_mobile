
/* WARNING: Function: __security_check_cookie replaced with injection: security_check_cookie */

void FUN_14009d830(longlong param_1,undefined8 param_2,ulonglong param_3)

{
  char cVar1;
  uint uVar2;
  int iVar3;
  int iVar4;
  undefined4 uVar5;
  uint uVar6;
  longlong lVar7;
  undefined4 *puVar8;
  longlong lVar9;
  undefined8 *puVar10;
  int iVar11;
  longlong *plVar12;
  undefined4 *puVar13;
  undefined8 uVar14;
  ulonglong uVar15;
  undefined7 uVar16;
  int iVar17;
  bool bVar18;
  undefined1 auStack_258 [32];
  undefined8 local_238;
  longlong local_230;
  int *local_228;
  undefined4 local_220;
  undefined1 local_218;
  undefined4 local_210;
  int local_208 [4];
  undefined8 local_1f8;
  undefined8 uStack_1f0;
  int local_1e8;
  int iStack_1e4;
  CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_> local_1e0 [8];
  undefined **local_1d8;
  undefined8 local_1d0;
  undefined8 uStack_1c8;
  undefined8 local_1c0;
  undefined8 uStack_1b8;
  undefined1 local_1b0;
  undefined4 local_1ac;
  undefined8 local_1a8;
  undefined8 uStack_1a0;
  undefined8 local_198;
  undefined8 uStack_190;
  undefined4 local_188;
  undefined4 uStack_184;
  undefined4 uStack_180;
  undefined4 uStack_17c;
  undefined4 local_178;
  undefined4 uStack_174;
  undefined4 uStack_170;
  undefined4 uStack_16c;
  undefined4 local_168;
  undefined1 local_158 [16];
  undefined8 local_148;
  undefined8 uStack_140;
  int local_138;
  undefined4 uStack_134;
  undefined8 uStack_130;
  undefined8 local_128;
  undefined8 uStack_120;
  undefined4 local_118;
  undefined4 uStack_114;
  undefined4 uStack_110;
  undefined4 uStack_10c;
  undefined4 local_108;
  undefined4 uStack_104;
  undefined4 uStack_100;
  undefined4 uStack_fc;
  undefined4 local_f8;
  undefined1 local_e8 [176];
  ulonglong local_38;
  
  local_38 = DAT_140168bd8 ^ (ulonglong)auStack_258;
  if (*(int *)(param_1 + 0x374) != 1) {
    return;
  }
  uVar14 = *(undefined8 *)(*(longlong *)(param_1 + 0x1210) + 0x608);
  uVar2 = FUN_140050e60(uVar14);
  uVar15 = (ulonglong)uVar2;
  iVar3 = FUN_140050e50(uVar14);
  local_1e8 = iVar3;
  uVar2 = FUN_140050e90(uVar14);
  iVar4 = FUN_140050e80(uVar14);
  if ((iVar4 < 0) || (*(longlong *)(DAT_14017aff0 + 0xa0) <= (longlong)iVar4)) {
                    /* WARNING: Subroutine does not return */
    AfxThrowInvalidArgException();
  }
  lVar9 = *(longlong *)(*(longlong *)(DAT_14017aff0 + 0x98) + (longlong)iVar4 * 8);
  local_138 = FUN_140050e70(uVar14);
  if (0 < local_138) {
    iVar3 = FUN_140050c80(uVar14);
    lVar7 = FUN_14004b520(*(undefined8 *)(param_1 + 0x1210));
    puVar8 = (undefined4 *)(lVar7 + iVar3);
    iVar3 = 0;
    if (0 < local_138) {
      puVar13 = &uStack_134;
      do {
        *puVar13 = *puVar8;
        puVar8 = puVar8 + 1;
        iVar3 = iVar3 + 1;
        puVar13 = puVar13 + 1;
      } while (iVar3 < local_138);
    }
    uVar5 = FUN_140050ee0(uVar14);
    iVar3 = FUN_14004f930(uVar5);
    if (iVar3 == 0) {
      uVar6 = *(uint *)(*(longlong *)(param_1 + 0x1210) + 0x5cc);
    }
    else {
      uVar6 = FUN_140050ee0(uVar14);
    }
    local_1d8 = CCryptKey::vftable;
    local_1d0 = *(undefined8 *)(lVar9 + 0x1a0);
    uStack_1c8 = *(undefined8 *)(lVar9 + 0x1a8);
    local_1c0 = *(undefined8 *)(lVar9 + 0x1b0);
    uStack_1b8 = *(undefined8 *)(lVar9 + 0x1b8);
    local_1b0 = *(undefined1 *)(lVar9 + 0x1c0);
    local_1ac = *(undefined4 *)(lVar9 + 0x1c4);
    local_1a8 = CONCAT44(uStack_134,local_138);
    uStack_1a0 = uStack_130;
    local_198 = local_128;
    uStack_190 = uStack_120;
    local_188 = local_118;
    uStack_184 = uStack_114;
    uStack_180 = uStack_110;
    uStack_17c = uStack_10c;
    local_178 = local_108;
    uStack_174 = uStack_104;
    uStack_170 = uStack_100;
    uStack_16c = uStack_fc;
    local_168 = local_f8;
    local_230 = param_1 + 0x1258;
    local_238 = &local_1d8;
    param_3 = (ulonglong)uVar6;
    (**(code **)(**(longlong **)(param_1 + 0x1220) + 0x50))
              (*(longlong **)(param_1 + 0x1220),&local_1a8,param_3,*(undefined4 *)(lVar9 + 0xd0));
    FUN_140012130(local_1e0,uVar6);
    ATL::CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>::
    ~CStringT<wchar_t,StrTraitMFC_DLL<wchar_t,ATL::ChTraitsCRT<wchar_t>_>_>(local_1e0);
    iVar3 = local_1e8;
  }
  *(undefined4 *)(*(longlong *)(param_1 + 0xac8) + 0x14) =
       *(undefined4 *)(*(longlong *)(param_1 + 0xac8) + 0x10);
  FUN_14008b4c0();
  iVar17 = *(int *)(param_1 + 0x374);
  if (iVar17 != 2) {
    bVar18 = iVar17 == 1;
  }
  else {
    bVar18 = DAT_14017a060 != 1;
  }
  FUN_1400ae480(iVar17 == 2 || iVar17 == 0,bVar18);
  FUN_1400ae050();
  FUN_140099210(param_1);
  if ((uVar2 - 0x10 & 0xffffffef) != 0) {
    local_148 = 0;
    uStack_140 = 0;
    cVar1 = FUN_140038930(DAT_14017aff0 + 200,iVar4,uVar15,&local_148);
    param_3 = uVar15;
    if (cVar1 != '\0') {
      local_1f8 = local_148;
      uStack_1f0 = uStack_140;
      cVar1 = FUN_140025fe0(&DAT_14017a030);
      local_228 = local_208;
      local_230 = CONCAT71(local_230._1_7_,cVar1 == '\0');
      local_238 = (undefined ***)CONCAT44(local_238._4_4_,iVar4);
      param_3 = (ulonglong)uVar2;
      lVar9 = FUN_140097cd0(param_1,&local_1f8,param_3,iVar3);
      if (lVar9 != 0) {
        if (uVar2 == 1) {
          uVar2 = 2;
        }
        else if (uVar2 == 2) {
          uVar2 = 1;
        }
        else if (uVar2 == 4) {
          uVar2 = 8;
        }
        else if (uVar2 == 8) {
          uVar2 = 4;
        }
        if (*(int *)(lVar9 + 0x10) != -1) {
          uVar5 = *(undefined4 *)(lVar9 + 0x14);
          iVar3 = *(int *)(lVar9 + 0x10);
          if ((iVar3 < 0) || (*(longlong *)(DAT_14017aff0 + 0xa0) <= (longlong)iVar3)) {
                    /* WARNING: Subroutine does not return */
            AfxThrowInvalidArgException();
          }
          uVar14 = *(undefined8 *)(*(longlong *)(DAT_14017aff0 + 0x98) + (longlong)iVar3 * 8);
          cVar1 = FUN_14009d1d0(param_1,uVar14);
          if (cVar1 != '\0') {
            FUN_140097770(param_1,local_e8,iVar3);
            local_210 = 0;
            local_218 = 0;
            local_220 = 0;
            local_228 = (int *)CONCAT44(local_228._4_4_,uVar2);
            local_230 = CONCAT44(local_230._4_4_,local_208[0]);
            local_238 = (undefined ***)local_e8;
            iVar3 = FUN_14009a500(param_1,uVar14,iVar3,uVar5);
            if (iVar3 != 0) {
              local_238 = (undefined ***)CONCAT44(local_238._4_4_,0xffffffff);
              FUN_14009ff40(param_1,DAT_140168598,1,0);
              plVar12 = (longlong *)(*(longlong *)(param_1 + 0x378) + 0x7e8);
              (**(code **)(*plVar12 + 0x10))(plVar12,2,L"Failed to switch between client systems");
            }
            FUN_14002da80(local_e8);
            return;
          }
          uVar16 = (undefined7)(param_3 >> 8);
          uVar14 = DAT_140168598;
          iVar3 = local_1e8;
          goto LAB_14009dc03;
        }
        uVar6 = FUN_1400408d0(param_1 + 0xd8,*(undefined4 *)(lVar9 + 0x14));
        uVar15 = (ulonglong)uVar6;
        puVar10 = (undefined8 *)FUN_140011090(local_158,*(undefined1 *)(param_1 + 0x108),uVar15);
        uVar14 = *puVar10;
        uStack_1f0 = puVar10[1];
        local_1f8._0_4_ = (int)uVar14;
        iVar4 = (int)local_1f8;
        local_1f8._4_4_ = (int)((ulonglong)uVar14 >> 0x20);
        iVar17 = local_1f8._4_4_;
        iVar11 = (int)((ulonglong)uStack_1f0 >> 0x20);
        local_1f8 = uVar14;
        if (uVar2 == 1) {
          iVar3 = (int)local_1f8 + 2;
LAB_14009dbc6:
          uVar15 = 0xffff;
          iVar11 = iVar11 - local_1f8._4_4_;
          local_1e8 = MulDiv(iVar11,local_208[0],0xffff);
          local_1e8 = iVar17 + local_1e8;
          uVar14 = local_1f8;
        }
        else {
          if (uVar2 == 2) {
            iVar3 = (int)uStack_1f0 + -2;
            goto LAB_14009dbc6;
          }
          if (uVar2 == 4) {
            iVar17 = local_1f8._4_4_ + 2;
            iVar3 = (int)uStack_1f0 - (int)local_1f8;
            uVar15 = 0xffff;
            iVar3 = MulDiv(iVar3,local_208[0],0xffff);
            local_1e8 = iVar17;
            iVar3 = iVar4 + iVar3;
            uVar14 = local_1f8;
          }
          else {
            iVar3 = local_1e8;
            if (uVar2 == 8) {
              iVar3 = (int)uStack_1f0 - (int)local_1f8;
              uVar15 = 0xffff;
              iVar3 = MulDiv(iVar3,local_208[0],0xffff);
              local_1e8 = iVar11 + -2;
              iVar3 = iVar4 + iVar3;
              uVar14 = local_1f8;
            }
          }
        }
        local_1f8 = uVar14;
        uVar16 = (undefined7)(uVar15 >> 8);
        uVar14 = CONCAT44(local_1e8,iVar3);
        iStack_1e4 = local_1e8;
        goto LAB_14009dc03;
      }
    }
  }
  uVar16 = (undefined7)(param_3 >> 8);
  uVar14 = DAT_1401685a0;
  iVar3 = local_1e8;
LAB_14009dc03:
  local_1e8 = iVar3;
  local_238 = (undefined ***)CONCAT44(local_238._4_4_,0xffffffff);
  FUN_14009ff40(param_1,uVar14,CONCAT71(uVar16,1),0);
  return;
}

