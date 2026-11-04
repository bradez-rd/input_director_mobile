
int * FUN_140097cd0(undefined8 param_1,int *param_2,int param_3,int param_4,undefined4 param_5,
                   undefined1 param_6,int *param_7)

{
  int iVar1;
  longlong lVar2;
  int iVar3;
  undefined1 uVar4;
  undefined4 uVar5;
  int *piVar6;
  uint uVar7;
  int iVar8;
  int iVar10;
  int iVar11;
  int iVar12;
  int iVar13;
  undefined8 local_res10;
  ulonglong uVar9;
  
  lVar2 = DAT_14017aff0;
  iVar11 = *param_2;
  iVar1 = param_2[3];
  iVar10 = param_2[1];
  local_res10 = 0;
  iVar8 = 0;
  iVar12 = (int)(0xffff / (longlong)(iVar1 - iVar10));
  iVar13 = (int)(0xffff / (longlong)(param_2[2] - iVar11));
  iVar3 = iVar11;
  if ((param_3 == 1) || (iVar3 = param_2[2], param_3 == 2)) {
    iVar8 = iVar3;
    uVar9 = (longlong)param_4 % (longlong)iVar12 & 0xffffffff;
    iVar10 = param_4 / iVar12 + iVar10;
    local_res10 = CONCAT44(iVar10,iVar8);
  }
  else {
    uVar7 = param_3 - 4;
    uVar9 = (ulonglong)uVar7;
    if (uVar7 == 0) {
      uVar9 = (longlong)param_4 % (longlong)iVar13 & 0xffffffff;
      iVar8 = param_4 / iVar13 + iVar11;
      local_res10 = CONCAT44(iVar10,iVar8);
    }
    else {
      iVar10 = iVar8;
      if (uVar7 == 4) {
        uVar9 = (longlong)param_4 % (longlong)iVar13 & 0xffffffff;
        iVar8 = param_4 / iVar13 + iVar11;
        local_res10 = CONCAT44(iVar1,iVar8);
        iVar10 = iVar1;
      }
    }
  }
  uVar4 = FUN_140025fe0(&DAT_14017a030,uVar9);
  uVar5 = FUN_140044e70(lVar2 + 0xb8,param_3);
  piVar6 = (int *)FUN_14004a5d0(lVar2 + 0xb8,local_res10,uVar5,uVar4,param_6,param_5);
  if (piVar6 != (int *)0x0) {
    if (param_3 - 1U < 2) {
      iVar11 = iVar12 * (piVar6[3] - piVar6[1]);
      iVar8 = param_4 % iVar12 + (iVar10 - piVar6[1]) * iVar12;
    }
    else {
      iVar11 = iVar13 * (piVar6[2] - *piVar6);
      iVar8 = param_4 % iVar13 + (iVar8 - *piVar6) * iVar13;
    }
    iVar8 = MulDiv(0xffff,iVar8,iVar11);
    *param_7 = iVar8;
  }
  return piVar6;
}

