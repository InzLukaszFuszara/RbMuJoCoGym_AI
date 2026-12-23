import hljs from 'highlight.js/lib/core';
import bash from 'highlight.js/lib/languages/bash';
import ruby from 'highlight.js/lib/languages/ruby';
import { useState } from 'react';
import { Button, Card } from 'react-bootstrap';
import Markdown from 'react-markdown';
import { picture } from './content.js';
import { useLanguage } from './i18n.jsx';

hljs.registerLanguage('ruby', ruby);
hljs.registerLanguage('bash', bash);

async function copyText(text) {
  try {
    await navigator.clipboard.writeText(text);
  } catch {
    // Schowek przeglądarki może być zablokowany dla pliku otwartego z dysku.
    const { activeElement: focused } = document;
    const area = document.createElement('textarea');
    area.value = text;
    document.body.append(area);
    area.select();
    document.execCommand('copy');
    area.remove();
    focused?.focus({ preventScroll: true }); // zaznaczenie pola zabrało fokus przyciskowi
  }
}

export function Code({ code, language = 'ruby' }) {
  const { t } = useLanguage();
  const [copied, setCopied] = useState(false);
  const copy = async () => {
    await copyText(code);
    setCopied(true);
    setTimeout(() => setCopied(false), 1500);
  };
  return (
    <div className="code position-relative">
      <Button size="sm" variant="outline-secondary" className="copy" onClick={copy}>
        {copied ? t.copied : t.copy}
      </Button>
      <pre className="mb-0 p-3">
        <code dangerouslySetInnerHTML={{ __html: hljs.highlight(code.trimEnd(), { language }).value }} />
      </pre>
    </div>
  );
}

export function Output({ text }) {
  const { t } = useLanguage();
  if (!text) return null;
  return (
    <div className="border-top">
      <div className="small text-body-secondary px-3 pt-2">{t.output}</div>
      <pre className="output mb-0 px-3 pb-3 pt-1">{text.trimEnd()}</pre>
    </div>
  );
}

// Obraz zapisany przez kod kroku pod tą samą nazwą.
function Picture({ image }) {
  const { lang, t } = useLanguage();
  if (!image) return null;
  return (
    <figure className="border-top mb-0 p-3">
      <img className="img-fluid rounded" src={picture(image.file)} alt={image.alt[lang]} />
      <figcaption className="small text-body-secondary mt-2">
        {t.picture} <code>{image.file}</code>: {image.alt[lang]}
      </figcaption>
    </figure>
  );
}

export const Text = ({ children }) => (
  <div className="text">
    <Markdown>{children}</Markdown>
  </div>
);

export default function Step({ step, number, language }) {
  const { lang, t } = useLanguage();
  return (
    <section className="step mb-5">
      <h2 className="h5">
        <span className="text-ruby">
          {t.step} {number}.
        </span>{' '}
        {step.title[lang]}
      </h2>
      <Text>{step.text[lang]}</Text>
      <Card className="overflow-hidden">
        <Code code={step.code} language={language} />
        <Output text={step.output} />
        <Picture image={step.image} />
      </Card>
    </section>
  );
}
