"""Draws the overview map on the Workflows docs page (docs/source/workflows.md)
as two standalone SVGs: _static/workflows/overview.svg (English) and
overview.es.svg (Spanish; Sphinx picks it for the Spanish build). Edit the
labels or stops here and run it again, from anywhere:

    python3 docs/make_workflow_svgs.py

Colours are written out (no CSS variables), so the files also work as plain
images."""
import os
from xml.sax.saxutils import escape

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'source', '_static', 'workflows')

L = {
 'en': dict(
  alta='Staff: new hire (Alta)', baja='Staff: leaving (Baja)', proj='Project Application',
  submit='Submit', id1='CBGP ID automatically', id2='assigned (Alta)',
  reqdb='Requests database', reqst='status Pending',
  mail='Email notification', pers='personnel office',
  decide='Accept or reject request',
  member='Member', pend='status Pending (still)', hist='status Historical',
  printa1='Print Alta PDF', printa2='for signatures', printb1='Print Baja PDF', printb2='for signatures',
  active1='Set status to Active', active2='by hand', photo='photo scheduler',
  projdb='Projects database', office='Projects Office', curate='Curate as…',
  filed1='Filed as one of', filed2='5 kinds of project',
  accept='Accept', save='Save',
  aria='Overview of the three member forms. Alta and Baja: submit, requests database, email notification to the personnel office, accept or reject; an accepted Alta leaves the member Pending until the status is set to Active by hand, which sends the photo email; an accepted Baja makes the member Historical. Project Application: submit, projects database, email notification to the Projects Office, curate as one of five kinds of project.'),
 'es': dict(
  alta='Personal: alta (nueva incorporación)', baja='Personal: baja', proj='Solicitud de proyecto',
  submit='Envío', id1='ID CBGP asignado', id2='automáticamente (alta)',
  reqdb='Base de datos de solicitudes', reqst='estado Pendiente',
  mail='Correo de aviso', pers='oficina de personal',
  decide='Aceptar o rechazar solicitud',
  member='Miembro', pend='estado Pendiente de alta (aún)', hist='estado Histórico',
  printa1='Imprimir PDF', printa2='de alta, para firmar', printb1='Imprimir PDF', printb2='de baja, para firmar',
  active1='Pasar a Activo', active2='a mano', photo='fotos de la tarjeta',
  projdb='Base de datos de proyectos', office='Oficina de Proyectos', curate='Clasificar como…',
  filed1='Archivado como uno de', filed2='5 tipos de proyecto',
  accept='Aceptar', save='Guardar',
  aria='Resumen de los tres formularios para miembros. Alta y baja: envío, base de datos de solicitudes, correo de aviso a la oficina de personal, aceptar o rechazar; un alta aceptada deja al miembro Pendiente de alta hasta que se pasa a mano a Activo, lo que envía el correo de la foto; una baja aceptada deja al miembro Histórico. Solicitud de proyecto: envío, base de datos de proyectos, correo de aviso a la Oficina de Proyectos, clasificar como uno de cinco tipos de proyecto.'),
}

RED, BLUE, AMBER, INK = '#e6261f', '#0a5cff', '#ffb400', '#111111'


def t(x, y, s, bold=False, anchor='middle', size=13, italic=False):
    attrs = f'x="{x}" y="{y}" font-size="{size}" text-anchor="{anchor}"'
    if bold:
        attrs += ' font-weight="700"'
    if italic:
        attrs += ' font-style="italic"'
    return f'<text {attrs}>{escape(s)}</text>'


def svg(k):
    d = L[k]
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1240 380" width="1240" height="380" role="img" aria-label="{escape(d["aria"], {chr(34): "&quot;"})}">',
         '<rect width="1240" height="380" fill="#ffffff"/>',
         f'<g font-family="Figtree, Helvetica, Arial, sans-serif" fill="{INK}">',
         f'<path d="M60 90 H1140" stroke="{RED}" stroke-width="12" stroke-linecap="round" fill="none"/>',
         f'<path d="M60 200 H1010" stroke="{BLUE}" stroke-width="12" stroke-linecap="round" fill="none"/>',
         f'<path d="M60 310 H880" stroke="{AMBER}" stroke-width="12" stroke-linecap="round" fill="none"/>']
    for x in (220, 380, 540, 700):  # stops Alta and Baja share
        o.append(f'<rect x="{x-18}" y="78" width="36" height="134" rx="18" fill="#ffffff" stroke="{INK}" stroke-width="5"/>')
    for x, y, c in [(60, 90, RED), (60, 200, BLUE), (60, 310, AMBER), (880, 90, RED), (1010, 90, RED), (1140, 90, RED),
                    (880, 200, BLUE), (1010, 200, BLUE)] + [(x, 310, AMBER) for x in (220, 380, 540, 700, 880)]:
        o.append(f'<circle cx="{x}" cy="{y}" r="13" fill="#ffffff" stroke="{c}" stroke-width="6"/>')
    o += [t(60, 16, d['alta'], True, 'start', 15), t(60, 240, d['baja'], True, 'start', 15), t(60, 282, d['proj'], True, 'start', 15),
          t(220, 36, d['submit'], True), t(220, 52, d['id1']), t(220, 68, d['id2']),
          t(380, 52, d['reqdb'], True), t(380, 68, d['reqst']),
          t(540, 52, d['mail'], True), t(540, 68, d['pers']),
          t(700, 52, d['decide'], True), t(700, 68, d['pers']),
          t(880, 52, d['member'], True), t(880, 68, d['pend']),
          t(880, 122, d['printa1'], True), t(880, 138, d['printa2']),
          t(1010, 122, d['active1'], True), t(1010, 138, d['active2']),
          t(1140, 52, d['mail'], True), t(1140, 68, d['photo']),
          t(880, 232, d['member'], True), t(880, 248, d['hist']),
          t(1010, 232, d['printb1'], True), t(1010, 248, d['printb2']),
          t(220, 342, d['submit']), t(380, 342, d['projdb']),
          t(540, 342, d['mail'], True), t(540, 358, d['office']),
          t(700, 342, d['curate'], True), t(700, 358, d['office']),
          t(880, 342, d['filed1'], True), t(880, 358, d['filed2']),
          t(790, 80, d['accept'], size=12, italic=True), t(790, 190, d['accept'], size=12, italic=True),
          t(790, 300, d['save'], size=12, italic=True),
          '</g>', '</svg>']
    return '\n'.join(o) + '\n'


for k, name in (('en', 'overview.svg'), ('es', 'overview.es.svg')):
    with open(f'{OUT}/{name}', 'w', encoding='utf-8') as f:
        f.write(svg(k))
print('written')
