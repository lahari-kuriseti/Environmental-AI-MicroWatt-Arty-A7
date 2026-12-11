# Flood dataset

- `kerala_rainfall.csv`: raw file, unchanged. Kerala subdivision, years 1901-2018 (118 rows): monthly rainfall (mm), `ANNUAL RAINFALL`, and `FLOODS` (YES/NO).
- `flood_clean.csv`: cleaned file used for training: `YEAR`, 12 monthly columns, `PREV_JJAS` (previous year's Jun-Sep total, mm), `flood` (1 = YES, 0 = NO). No missing values or duplicates were found. 1901 is dropped because it has no previous year, leaving 117 rows (1902-2018).

**Source:** copied from https://github.com/smaranjitghose/floodater (`data/kerala_rainfall.csv`), MIT licence, (c) 2020 Smaranjit Ghose.
That repo says the data was made from India Meteorological Department rainfall data published on data.gov.in under the
Government Open Data License - India. Please keep this attribution.

**About the `FLOODS` column:** its derivation is not documented in the source repo. It equals "annual rainfall > 2914.6 mm" for 117 of 118 years
(the exception is 2001), so it looks rainfall-derived rather than a log of observed floods. That is why `ANNUAL RAINFALL` is not used as a model input.

Class balance: 60 flood years, 58 non-flood years.
