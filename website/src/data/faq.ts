import { released, site, version } from './site';

export const faq: { question: string; answer: string }[] = [
  {
    question: 'Is Aright free?',
    answer: 'Yes. Aright is free and open source under the MIT license, with no account and no paid version.',
  },
  {
    question: 'Can I download it now?',
    answer: released
      ? `Yes. Version ${version} is a beta, and the download is on this page.`
      : `Not yet. The first beta, ${version}, is not out, so there is no download or cask to point you to.`,
  },
  {
    question: 'Which Macs does it run on?',
    answer: `macOS ${site.minimumMacOS} or later. So far it has been checked only on macOS 26.`,
  },
  {
    question: 'Why does macOS stop it the first time?',
    answer:
      'Aright is not notarized by Apple. Open it once, click Done, then go to System Settings, Privacy & Security, and choose Open Anyway. On macOS 14, right-click it and choose Open instead. You do this once.',
  },
  {
    question: 'Why does it ask for Accessibility?',
    answer:
      'macOS requires that permission before one app can move or resize the windows of another. It is the only permission Aright asks for, and it needs no Screen Recording.',
  },
  {
    question: 'How is this different from snapping windows?',
    answer:
      'Snapping places the window you drag. Aright takes the windows already open on your screen and arranges them together with one press, then offers another shape if you press again.',
  },
  {
    question: 'What does it do with several screens or desktops?',
    answer:
      'A press arranges the screen you are working in, on the desktop you are looking at. It never moves a window to another desktop.',
  },
  {
    question: 'Can I change the shortcuts?',
    answer: 'Yes. A shortcut needs Control, or Command with Option, so that it never gets in the way of typing.',
  },
];
