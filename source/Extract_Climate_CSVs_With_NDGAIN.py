"""Read six climate tables from CSVs, extracted folders, or ZIP archives.

Default input: the "Source data" directory beside this script.
Default output: "csv_files" inside the input directory; original inputs are preserved.
"""

from argparse import ArgumentParser
from csv import reader, writer
from io import StringIO
from pathlib import Path, PurePosixPath
import re
from zipfile import ZipFile


ARCHIVES = (
    ("historical_emissions", "historical_emissions.csv", None),
    ("annual-temperature-anomalies", "annual-temperature-anomalies.csv", None),
    ("world-bank-income-groups", "world-bank-income-groups.csv", None),
    ("WorldBank_GDP_PPP_2021", "WorldBank_GDP_PPP_2021.csv", "API_NY.GDP.MKTP.PP.KD_"),
    ("WorldBank_Electricity_Access", "WorldBank_Electricity_Access.csv", "API_EG.ELC.ACCS.ZS_"),
)
WDI_HEADER = ["Country Name", "Country Code", "Indicator Name", "Indicator Code"]


def find_archive(source_dir, stem):
    expected = source_dir / f"{stem}.zip"
    if expected.is_file():
        return expected
    copies = sorted(path for path in source_dir.glob(f"{stem}*.zip") if path.is_file()
                    and re.sub(r"\s*\(\d+\)$", "", path.stem) == stem)
    if len(copies) == 1:
        return copies[0]
    if not copies:
        raise FileNotFoundError(f"Missing source archive: {expected}")
    raise ValueError(f"Multiple copies of {stem}.zip. Put the intended copy in the source folder.")


def read_main_csv(archive_path, csv_name, indicator_prefix):
    with ZipFile(archive_path) as archive:
        entries = [(entry, PurePosixPath(entry.filename).name)
                   for entry in archive.infolist() if not entry.is_dir()]
        if indicator_prefix:
            matches = [entry for entry, name in entries
                       if name.startswith(indicator_prefix) and name.casefold().endswith(".csv")]
        else:
            matches = [entry for entry, name in entries if name == csv_name]
        if len(matches) != 1:
            raise ValueError(f"Expected one main data CSV in {archive_path.name}; found {len(matches)}.")
        data = archive.read(matches[0])

    if not indicator_prefix:
        return data
    lines = data.splitlines(keepends=True)
    for position, line in enumerate(lines):
        columns = next(reader([line.decode("utf-8-sig")]))
        if columns[:4] == WDI_HEADER:
            return b"".join(lines[position:])
    raise ValueError(f"Could not find the World Bank column headers in {archive_path.name}.")


ND_ARCHIVES = ('nd_gain_country_index_2026_release_data_v2', 'ndgain_countryindex_2026')
ND_HEADER = ['ISO3', 'Name', '1995', '1996', '1997', '1998', '1999', '2000', '2001', '2002', '2003', '2004', '2005', '2006', '2007', '2008', '2009', '2010', '2011', '2012', '2013', '2014', '2015', '2016', '2017', '2018', '2019', '2020', '2021', '2022', '2023', '2024']


BLOCKED_FOLDERS = {"csv_files", "selected_columns", "_audit", "__MACOSX", ".venv", "__pycache__"}


def allowed_file(path, source_dir):
    return not any(part in BLOCKED_FOLDERS for part in path.relative_to(source_dir).parts)


def unique_path(paths, description):
    paths = sorted(set(paths))
    if len(paths) > 1:
        names = "\n".join(str(path) for path in paths)
        raise ValueError(f"Multiple source files for {description}. Keep one intended copy:\n{names}")
    return paths[0] if paths else None


def find_loose_csv(source_dir, csv_name, indicator_prefix=None):
    direct = source_dir / csv_name
    if direct.is_file():
        return direct
    files = [path for path in source_dir.rglob("*")
             if path.is_file() and allowed_file(path, source_dir)]
    named = [path for path in files
             if re.sub(r"\s*\(\d+\)(?=\.[^.]+$)", "", path.name).casefold() == csv_name.casefold()]
    found = unique_path(named, csv_name)
    if found is not None:
        return found
    if indicator_prefix:
        found = unique_path([path for path in files
                             if path.name.casefold().startswith(indicator_prefix.casefold())
                             and path.suffix.casefold() == ".csv"], csv_name)
    return found


def normalize_wdi(data, description):
    lines = data.splitlines(keepends=True)
    for index, line in enumerate(lines):
        columns = next(reader([line.decode("utf-8-sig")]))
        if columns[:4] == WDI_HEADER:
            return b"".join(lines[index:])
    raise ValueError(f"Could not find World Bank column headers in {description}.")


def read_main_source(source_dir, stem, csv_name, indicator_prefix):
    path = find_loose_csv(source_dir, csv_name, indicator_prefix)
    if path is not None:
        data = path.read_bytes()
        return normalize_wdi(data, path) if indicator_prefix else data
    return read_main_csv(find_archive(source_dir, stem), csv_name, indicator_prefix)


def validate_ndgain(raw, description):
    rows = list(reader(StringIO(raw.decode("utf-8-sig"))))
    if not rows or rows[0] != ND_HEADER or any(len(row) != len(ND_HEADER) for row in rows):
        raise ValueError(f"ND-GAIN CSV in {description} must match ISO3, Name, and 1995-2024 in source order.")
    output = StringIO(newline="")
    writer(output, lineterminator="\r\n").writerows(rows)
    return output.getvalue().encode("utf-8-sig")


def read_ndgain(source_dir):
    canonical = find_loose_csv(source_dir, "ndgain_score.csv")
    if canonical is not None:
        return validate_ndgain(canonical.read_bytes(), canonical)
    extracted = [path for path in source_dir.rglob("gain.csv")
                 if path.is_file() and path.parts[-2:] == ("gain", "gain.csv")
                 and allowed_file(path, source_dir)]
    found = unique_path(extracted, "ND-GAIN gain/gain.csv")
    if found is not None:
        return validate_ndgain(found.read_bytes(), found)
    for stem in ND_ARCHIVES:
        try:
            archive_path = find_archive(source_dir, stem)
            break
        except FileNotFoundError:
            continue
    else:
        raise FileNotFoundError(
            f"Put the ND-GAIN release folder, release ZIP, or ndgain_score.csv in {source_dir}."
        )
    with ZipFile(archive_path) as archive:
        members = [entry for entry in archive.infolist() if not entry.is_dir()
                   and PurePosixPath(entry.filename).parts[-2:] == ("gain", "gain.csv")
                   and "__MACOSX" not in PurePosixPath(entry.filename).parts]
        if len(members) != 1:
            raise ValueError(f"Expected one gain/gain.csv in {archive_path.name}.")
        return validate_ndgain(archive.read(members[0]), archive_path.name)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("source_dir", nargs="?", type=Path,
                        default=Path(__file__).resolve().parent / "Source data",
                        help="Default: Source data beside this script.")
    parser.add_argument("--output-dir", type=Path, help="Default: csv_files inside the source folder.")
    args = parser.parse_args()
    args.source_dir = args.source_dir.resolve()
    if not args.source_dir.is_dir():
        raise FileNotFoundError(f"Source directory does not exist: {args.source_dir}")
    output = (args.output_dir or args.source_dir / "csv_files").resolve()
    if output == args.source_dir:
        raise ValueError("Choose a separate output directory so raw CSVs are not overwritten.")
    tables = [
        (csv_name, read_main_source(args.source_dir, stem, csv_name, prefix))
        for stem, csv_name, prefix in ARCHIVES
    ]
    tables.append(('ndgain_score.csv', read_ndgain(args.source_dir)))
    output.mkdir(parents=True, exist_ok=True)
    for name, data in tables:
        target = output / name
        target.write_bytes(data)
        print(target.resolve())


if __name__ == "__main__":
    main()
