# Hotel Booking Cancellation Monitoring — Streamlit

A local, interactive academic application for VS Code, based on your actual hotel files, Power BI screenshots and Project 2 presentation. No Power BI installation needed to run this app.

## Run in VS Code (Windows)

1. Extract the ZIP using Extract All. Open the extracted `Hotel_Analytics_Streamlit` folder in VS Code (File > Open Folder).
2. Install Python 3.11 or 3.12 if not already installed. Install the Python extension in VS Code.
3. Open Terminal > New Terminal. Run these commands one by one:

```powershell
py -3.11 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m streamlit run app.py
```

If you have Python 3.12 instead, change `py -3.11` to `py -3.12`. If `py` is not recognized, try `python -m venv .venv`.

4. The app opens in your browser, usually http://localhost:8501. If not, paste the local URL printed in the terminal into the browser.
5. Login: `admin` / `Hotel@123` (case-sensitive). To stop the server press Ctrl+C in the terminal.

Alternatively run `start_app.bat` from the extracted folder on Windows. It creates the environment and installs packages when needed. The first installation needs an internet connection.

## Pages
- Home Page: four project KPIs and navigation tiles.
- About the Company: two anonymized Portuguese hotels, business context, objectives, stakeholders and data limitations. No fictional company name.
- Bookings Overview: four original KPIs, four slicers, trend, hotel comparison, market segment donut, country ranking.
- Cancellation Risk: four original KRIs, four slicers, monthly trend, lead-time bands, deposit type and top five countries among countries with at least 100 selected bookings.
- Revenue at Risk: four financial KPIs, four slicers, stacked kept/cancelled value trend, two cancelled-value bar charts, hotel-level matrix.
- Guest & Booking Profile: four KPIs, four slicers, country ranking, average stay, meal plan donut, special requests by customer type.
- Predictive Analysis: logistic regression with chronological holdout, risk bands, booking scenario form, review queue and CSV export; linear regression for monthly arrivals and cancelled booking value, historical next-season projection; rule-based guest grouping and recommendations. Only these two regression model families are used.

## Files
`app.py` UI and login; `analytics.py` data preparation and metrics; `models.py` regression functions; `data/` contains the original two hotel CSVs and country lookup; `assets/logo.png` cropped from the provided design reference; `.streamlit/` contains theme and local demo credentials; `requirements.txt` dependencies.

## Data validation and decisions
The source files have 119,390 records and 44,224 cancellations. All rows retained, including flagged exact duplicates, consistent with the PPT baseline. Two ADR values outside 0–1000 excluded; missing child counts treated as zero for guest totals. Country names mapped using the supplied lookup. Date slicers use actual arrival-date range rather than extra calendar dates. No fabricated values. KPIs: 409,257 booked nights; ADR 101.79; lead time 104.01; cancellation 37.04%; no-show 1.01%; repeated-guest cancellation 14.49%; estimated kept value 26.00M; cancelled value 16.72M; cancelled-value share 39.14%; mean cancelled value 378.12; guests 234,988; stay 3.43; repeat 3.19%; requests 0.57. Currency unspecified. Booking value estimates are not actual cash loss. The hotel-level matrix is a recommended enhancement to the Power BI summary table. The app rebuilds the visuals rather than embedding static Power BI screenshots.

The predictive notebook is adapted to standalone pandas/scikit-learn. Country is excluded from logistic model inputs to avoid nationality-based targeting; model scores therefore can differ from the earlier Databricks model. Train earlier arrivals, hold out May–Aug 2017. Risk bands are low <=25%, medium >25% to 50%, high >50%; classification threshold 50%. Linear regression uses month index plus seasonal sine/cosine. September–November 2017 is a historical next-season example, not a current forecast. No post-booking fields or automatic adverse decisions. No verified booking-creation dates or capacity data, no prediction intervals. Guest grouping is based on party size, not verified travel purpose.

## Authentication
Demo credentials live in `.streamlit/secrets.toml`; edit them locally. This is a session-gated classroom app, not production authentication. Do not expose it publicly with the included credentials or commit secrets to GitHub. The included `.gitignore` excludes secrets.

## Verification
Python source syntax and the numerical data/model functions were tested on the included CSVs. Streamlit was not available in the build environment, so full browser rendering and UI interaction could not be tested there. Run locally after installing the requirements. If something fails, send the exact terminal error. This ZIP does not modify your Power BI file.
