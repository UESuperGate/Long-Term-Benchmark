/** PlansConstants.java */
export const FREE_PLAN_ID: number = 1;
export const PREMIUM_PLAN_ID: number = 1003;
export const BUSINESS_PLAN_ID: number = 1008;
export const JETPACK_PREMIUM_PLAN_ID: number = 2000;
export const JETPACK_BUSINESS_PLAN_ID: number = 2001;

export function shouldShowPremiumThemes(planId: number): boolean {
  return planId === PREMIUM_PLAN_ID || planId === BUSINESS_PLAN_ID ||
    planId === JETPACK_PREMIUM_PLAN_ID || planId === JETPACK_BUSINESS_PLAN_ID;
}

export function canActivatePremiumThemeDirectly(planId: number): boolean {
  return planId === PREMIUM_PLAN_ID || planId === BUSINESS_PLAN_ID;
}