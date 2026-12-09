import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';

export default defineConfig({
  site: 'https://francisbreit.github.io',
  base: '/setup-mno',
  integrations: [
    starlight({
      title: 'Setup MNO Docs',
      logo: {
        src: './src/assets/setup-mno-logo.svg',
      },
      social: {
        github: 'https://github.com/francisbreit/setup-mno',
      },
      defaultLocale: 'root',
      locales: {
        root: {
          label: 'English',
          lang: 'en',
        },
        'pt-br': {
          label: 'Português (Brasil)',
          lang: 'pt-BR',
        },
        es: {
          label: 'Español',
          lang: 'es',
        },
      },
      sidebar: [
        {
          label: 'Getting Started',
          translations: {
            'pt-BR': 'Primeiros Passos',
            es: 'Primeros Pasos',
          },
          items: [
            {
              label: 'Quickstart (VPS)',
              translations: {
                'pt-BR': 'Instalação Rápida (VPS)',
                es: 'Inicio Rápido (VPS)',
              },
              slug: 'getting-started/quickstart',
            },
            {
              label: 'Windows WSL2 Local Lab',
              translations: {
                'pt-BR': 'Laboratório Local no WSL2',
                es: 'Laboratorio Local WSL2',
              },
              slug: 'getting-started/wsl2-local-lab',
            },
          ],
        },
        {
          label: 'Security & Architecture',
          translations: {
            'pt-BR': 'Segurança e Arquitetura',
            es: 'Seguridad y Arquitectura',
          },
          items: [
            {
              label: '3-Layer Zero-Trust Hardening',
              translations: {
                'pt-BR': 'Blindagem em 3 Camadas',
                es: 'Blindaje en 3 Capas',
              },
              slug: 'architecture/security-layers',
            },
          ],
        },
        {
          label: 'Community & Sponsorship',
          translations: {
            'pt-BR': 'Comunidade e Apoio',
            es: 'Comunidad y Apoyo',
          },
          items: [
            {
              label: 'Support Setup MNO (PayPal & Pix)',
              translations: {
                'pt-BR': 'Apoiar o Projeto (Pix & PayPal)',
                es: 'Apoyar el Proyecto (PayPal & Pix)',
              },
              slug: 'guides/support-project',
            },
          ],
        },
      ],
    }),
  ],
});
