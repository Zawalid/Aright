import { links, releaseLinks, site, version } from './site';

export function appData() {
  return {
    '@context': 'https://schema.org',
    '@type': 'SoftwareApplication',
    name: site.name,
    description: site.description,
    applicationCategory: 'UtilitiesApplication',
    operatingSystem: `macOS ${site.minimumMacOS} or later`,
    softwareVersion: version,
    url: site.url,
    license: 'https://opensource.org/license/mit',
    isAccessibleForFree: true,
    offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
    author: { '@type': 'Person', name: 'Walid Zakan', url: links.author },
    ...(releaseLinks ? { downloadUrl: releaseLinks.download, codeRepository: releaseLinks.repo } : {}),
  };
}
