// Ported from org.wordpress.android.ui.{stats.*, plans.*}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export type StatsGranularity = 'DAYS' | 'WEEKS' | 'MONTHS' | 'YEARS';

export interface StatsPeriodSummary {
  granularity: StatsGranularity;
  periodLabel: string;
  views: number;
  visitors: number;
  likes: number;
  comments: number;
  viewsPerVisitor: number;
}

export function summarizeStatsPeriod(
  granularity: StatsGranularity,
  periodLabel: string,
  views: number,
  visitors: number,
  likes: number,
  comments: number
): StatsPeriodSummary {
  const safeViews = Math.max(0, views);
  const safeVisitors = Math.max(0, visitors);
  const vpv = safeVisitors > 0 ? Math.round((safeViews / safeVisitors) * 10) / 10 : 0;
  return {
    granularity,
    periodLabel,
    views: safeViews,
    visitors: safeVisitors,
    likes: Math.max(0, likes),
    comments: Math.max(0, comments),
    viewsPerVisitor: vpv,
  };
}

export interface PlanTierSummary {
  productId: number;
  slug: string;
  name: string;
  tagline: string;
  isFree: boolean;
  isCurrent: boolean;
  features: string[];
}

export function catalogPlans(currentSlug: string = 'free_plan'): PlanTierSummary[] {
  const clean = currentSlug.trim().toLowerCase();
  const defs: PlanTierSummary[] = [
    { productId: 1, slug: 'free_plan', name: 'WordPress.com Free', tagline: 'Get started with essential blogging tools.', isFree: true, isCurrent: false, features: ['1 GB storage', 'Subdomain site address'] },
    { productId: 1009, slug: 'personal-bundle', name: 'Personal', tagline: 'Remove WordPress.com ads and connect a custom domain.', isFree: false, isCurrent: false, features: ['6 GB storage', 'Custom domain', 'Email support'] },
    { productId: 1003, slug: 'value_bundle', name: 'Premium', tagline: 'Advanced customization, themes and monetization.', isFree: false, isCurrent: false, features: ['13 GB storage', 'Premium themes', 'Google Analytics'] },
    { productId: 1008, slug: 'business-bundle', name: 'Business', tagline: 'Install third-party plugins, custom themes and SFTP.', isFree: false, isCurrent: false, features: ['50 GB storage', 'Plugins & custom themes', 'Automated backups'] },
  ];
  return defs.map((plan: PlanTierSummary): PlanTierSummary => ({
    productId: plan.productId,
    slug: plan.slug,
    name: plan.name,
    tagline: plan.tagline,
    isFree: plan.isFree,
    isCurrent: plan.slug === clean,
    features: plan.features.slice(),
  }));
}
