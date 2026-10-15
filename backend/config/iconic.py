"""The ~60 most recognizable S&P 500 names, past and present (03 S2.3).

Excluded from blind decks (Instructions §3: accept that experts recognize
icons; the daily curator removes the obvious ones). Includes historical
tickers so 1999/2007 universes are covered too.
"""

ICONIC_TICKERS = frozenset(
    {
        # Big tech, current and historical tickers
        "AAPL", "MSFT", "AMZN", "GOOGL", "GOOG", "META", "FB", "TSLA", "NVDA",
        "NFLX", "INTC", "CSCO", "ORCL", "AMD", "QCOM", "ADBE", "CRM", "PYPL",
        "IBM", "HPQ", "DELL", "YHOO", "EBAY", "AOL", "UBER", "ABNB",
        # Consumer icons
        "KO", "PEP", "MCD", "SBUX", "NKE", "DIS", "WMT", "COST", "HD", "TGT",
        "PG", "CL", "MO", "PM", "KHC", "GIS",
        # Finance
        "JPM", "BAC", "GS", "MS", "C", "WFC", "V", "MA", "AXP", "BRK.B",
        "BRK.A", "LEH", "BSC", "AIG",
        # Industrial / energy / autos
        "XOM", "CVX", "BA", "GE", "F", "GM", "CAT", "MMM", "ENRN", "GME",
        # Health / telecom
        "JNJ", "PFE", "MRK", "UNH", "T", "VZ", "CMCSA",
    }
)
