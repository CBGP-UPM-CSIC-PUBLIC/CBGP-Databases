#!/usr/bin/env python3
"""Builds every derived CSV the Ruby loaders need, from the institute's raw
source files alone - so today's whole database state can be regenerated
from source files + scripts only, never from any session-specific scratch
file. Run this before personnel_loader.rb / activos_consolidation_loader.rb.

Usage: python3 build_derived_inputs.py <source_dir> <output_dir>

Reads from <source_dir>:
  personal_CBGP_FINAL_MERGED.csv       (ISO-8859-1, semicolon-delimited)
  usuarios_historico_cbgp_*.xlsx       (first matching file)
  usuarios_activos_cbgp_*.xlsx         (first matching file)
  CBGP. ORCID Codes.xlsx

Writes to <output_dir>:
  activos_export.csv              - usuarios_activos, cleaned to plain CSV
  category_dictionary.csv         - Spanish "Categoría Según Reglamento"
                                     label -> ontology member_category code,
                                     derived empirically by joining
                                     usuarios_historico to the already-
                                     ontology-coded personal_CBGP_FINAL_
                                     MERGED on (DNI, start date), majority
                                     vote per label (see project memory
                                     project_activos_historico_consolidation
                                     for why this beats guessing a
                                     translation by hand)
  research_area_dictionary.csv    - same technique, "Grupo" label ->
                                     member_research_area_group code
  orcid_codes.csv                 - CBGP ORCID Codes.xlsx, cleaned to plain
                                     CSV (surname, given, orcid)
"""
import csv
import datetime
import glob
import re
import sys
from collections import Counter, defaultdict

import openpyxl


def norm_dni(value):
    return re.sub(r'[\s-]', '', str(value or '')).upper()


def clean(value):
    if value is None:
        return ''
    return str(value).replace('_x000D_', '\n').strip()


def first_match(source_dir, pattern):
    matches = sorted(glob.glob(f'{source_dir}/{pattern}'))
    if not matches:
        sys.exit(f'no file matching {pattern!r} found in {source_dir}')
    return matches[0]


def parse_export_date(value):
    value = (value or '').strip()
    if not value:
        return None
    try:
        return datetime.datetime.strptime(value, '%d/%m/%Y').date()
    except ValueError:
        return None


def build_activos_export(source_dir, output_dir):
    path = first_match(source_dir, 'usuarios_activos_cbgp_*.xlsx')
    wb = openpyxl.load_workbook(path, data_only=True, read_only=True)
    ws = wb[wb.sheetnames[0]]
    rows = list(ws.iter_rows(min_row=1, values_only=True))
    header = [str(h).strip() if h else '' for h in rows[0]]

    out_path = f'{output_dir}/activos_export.csv'
    with open(out_path, 'w', newline='', encoding='utf-8') as f:
        writer = csv.writer(f)
        writer.writerow(header)
        for row in rows[1:]:
            writer.writerow([
                v.strftime('%Y-%m-%d') if isinstance(v, datetime.datetime) else clean(v)
                for v in row
            ])
    print(f'wrote {len(rows) - 1} rows to {out_path}')


def build_label_dictionaries(source_dir, output_dir):
    historico_path = first_match(source_dir, 'usuarios_historico_cbgp_*.xlsx')
    wb = openpyxl.load_workbook(historico_path, data_only=True, read_only=True)
    ws = wb[wb.sheetnames[0]]
    hist_rows = list(ws.iter_rows(min_row=2, values_only=True))
    hist_idx = defaultdict(list)
    for r in hist_rows:
        dni = norm_dni(r[5])
        start = r[9].date() if hasattr(r[9], 'date') else None
        # columns: 11=Categoria, 12=Categoria Segun Reglamento, 14=Grupo
        hist_idx[(dni, start)].append((r[12], r[14]))

    merged_path = f'{source_dir}/personal_CBGP_FINAL_MERGED.csv'
    with open(merged_path, encoding='iso-8859-1', newline='') as f:
        merged_rows = list(csv.reader(f, delimiter=';', quotechar='"'))
    header = merged_rows[0]
    dni_i = header.index('member_dni_nie_pas')
    start_i = header.index('member_start_date')
    cat_i = header.index('member_category')
    rag_i = header.index('member_research_area_group')

    cat_dict = defaultdict(Counter)
    rag_dict = defaultdict(Counter)
    matched = 0
    for r in merged_rows[1:]:
        dni = norm_dni(r[dni_i])
        start = parse_export_date(r[start_i])
        key = (dni, start)
        if key not in hist_idx:
            continue
        categoria_reg, grupo = hist_idx[key][0]
        if r[cat_i] and categoria_reg:
            cat_dict[clean(categoria_reg)][r[cat_i]] += 1
        if r[rag_i] and grupo:
            rag_dict[clean(grupo)][r[rag_i]] += 1
        matched += 1

    cat_out = f'{output_dir}/category_dictionary.csv'
    with open(cat_out, 'w', newline='', encoding='utf-8') as f:
        writer = csv.writer(f)
        writer.writerow(['label', 'code'])
        for label, counts in cat_dict.items():
            writer.writerow([label, counts.most_common(1)[0][0]])

    rag_out = f'{output_dir}/research_area_dictionary.csv'
    with open(rag_out, 'w', newline='', encoding='utf-8') as f:
        writer = csv.writer(f)
        writer.writerow(['label', 'code'])
        for label, counts in rag_dict.items():
            writer.writerow([label, counts.most_common(1)[0][0]])

    print(f'matched {matched} rows; wrote {len(cat_dict)} category labels to {cat_out}, '
          f'{len(rag_dict)} research-area labels to {rag_out}')


def build_orcid_codes(source_dir, output_dir):
    path = f'{source_dir}/CBGP. ORCID Codes.xlsx'
    wb = openpyxl.load_workbook(path, data_only=True, read_only=True)
    ws = wb[wb.sheetnames[0]]
    rows = list(ws.iter_rows(min_row=3, values_only=True))

    out_path = f'{output_dir}/orcid_codes.csv'
    n = 0
    with open(out_path, 'w', newline='', encoding='utf-8') as f:
        writer = csv.writer(f)
        writer.writerow(['surname', 'given', 'orcid'])
        for r in rows:
            if r[0] and r[2]:
                writer.writerow([clean(r[0]), clean(r[1]), clean(r[2])])
                n += 1
    print(f'wrote {n} rows to {out_path}')


# --- Curated corrections (source_dir/Curated/, optional) -------------------
#
# The loaders' curation reports (*_needs_cbgp_id_curation.csv,
# *_status_anomalies_curation.csv) went to the institute's administrators,
# who sent them back corrected as .xlsx. This stage turns those answers, plus
# our own recorded decisions (Curated/id_corrections.csv), into plain CSVs that
# personnel_loader.rb applies on the next reload - so a reload reproduces the
# corrections instead of needing a patch pass over the live store.
#
# A person_key is personnel_loader.rb's grouping key: the normalized
# DNI/NIE/passport, or "__no_dni_row<N>__" for a row with a placeholder
# document number (N = 0-based data-row index in personal_CBGP_FINAL_MERGED.csv,
# so these keys are only valid for that exact file).

def read_curated_sheet(path, sheet=None, header_rows=1):
    """Non-blank rows of a curated workbook, after its header row(s)."""
    wb = openpyxl.load_workbook(path, data_only=True, read_only=True)
    ws = wb[sheet] if sheet else wb.worksheets[0]
    rows = [r for r in ws.iter_rows(values_only=True) if any(c not in (None, '') for c in r)]
    return rows[header_rows:]


def build_curated_corrections(source_dir, output_dir):
    curated = f'{source_dir}/Curated'
    if not glob.glob(f'{curated}/*'):
        print(f'no {curated}/ folder - skipping curated corrections')
        return

    # Our own decisions about values in the administrators' answers.
    id_corrections = {}
    with open(f'{curated}/id_corrections.csv', encoding='utf-8', newline='') as f:
        for r in csv.DictReader(f):
            id_corrections[int(r['from_id'])] = (int(r['to_id']), r['reason'])

    # 1. CBGP IDs: the administrators' answers to *_needs_cbgp_id_curation.csv
    #    (columns: person_key, names, ID; one header row, Excel's "Column1...").
    ids, notes = {}, {}
    for key, _names, cbgp_id in read_curated_sheet(
            first_match(curated, '*needs_cbgp_id_curation_corregido.xlsx'), header_rows=1):
        if key == 'dni_key' or cbgp_id in (None, ''):
            continue
        cbgp_id = int(cbgp_id)
        if cbgp_id in id_corrections:
            notes[str(key)] = f'ID {cbgp_id} corrected to {id_corrections[cbgp_id][0]}: {id_corrections[cbgp_id][1]}'
            cbgp_id = id_corrections[cbgp_id][0]
        ids[str(key)] = cbgp_id

    # Several person_keys may share one ID: one person recorded under several
    # document numbers. personnel_loader.rb merges them (one rule for IDs from
    # every source). But the curated IDs must not collide with the legacy IDs
    # already in use elsewhere.
    in_use = set()
    with open(f'{source_dir}/id_CBGP.csv', encoding='utf-8-sig', newline='') as f:
        in_use |= {int(r['member_cbgp_id']) for r in csv.DictReader(f) if r['member_cbgp_id'].strip()}
    with open(f'{output_dir}/activos_export.csv', encoding='utf-8', newline='') as f:
        in_use |= {int(float(r['ID_Unico'])) for r in csv.DictReader(f) if r['ID_Unico'].strip()}
    clashes = sorted(set(ids.values()) & in_use)
    if clashes:
        sys.exit(f'curated CBGP IDs already used by another person: {clashes}')

    with open(f'{output_dir}/cbgp_id_curated.csv', 'w', newline='', encoding='utf-8') as f:
        writer = csv.writer(f)
        writer.writerow(['person_key', 'cbgp_id', 'note'])
        for key, cbgp_id in sorted(ids.items()):
            writer.writerow([key, cbgp_id, notes.get(key, '')])

    # 2. Statuses: the administrators' answers to *_status_anomalies_curation.csv, sheet "Trabajo"
    #    (person_key, BAJA, Nombre, Apellidos, Fecha alta, Fecha Baja, then free notes).
    #    A baja date makes the person historical with that end date; a note of
    #    "ACTIVO" means still here (the date is then a planned end). No date: left uncurated.
    statuses = []
    for r in read_curated_sheet(first_match(curated, '*status_anomalies_curation_corregido.xlsx'), sheet='Trabajo'):
        key, baja = str(r[0]), r[5]
        note = ' '.join(str(c).strip() for c in r[6:] if c not in (None, ''))
        if not isinstance(baja, datetime.datetime):
            print(f'  status left uncurated for {key}: no baja date ({note or "no note"})')
            continue
        status = 'active' if note.upper() == 'ACTIVO' else 'historical'
        statuses.append([key, status, baja.date().isoformat(), note])
    with open(f'{output_dir}/status_curated.csv', 'w', newline='', encoding='utf-8') as f:
        writer = csv.writer(f)
        writer.writerow(['person_key', 'status', 'end_date', 'note'])
        writer.writerows(sorted(statuses))

    print(f'curated: {len(ids)} CBGP IDs ({len(notes)} corrected), {len(statuses)} statuses')


def main():
    if len(sys.argv) != 3:
        sys.exit(f'usage: {sys.argv[0]} <source_dir> <output_dir>')
    source_dir, output_dir = sys.argv[1], sys.argv[2]

    build_activos_export(source_dir, output_dir)
    build_label_dictionaries(source_dir, output_dir)
    build_orcid_codes(source_dir, output_dir)
    build_curated_corrections(source_dir, output_dir)


if __name__ == '__main__':
    main()
