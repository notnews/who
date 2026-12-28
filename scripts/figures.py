"""figures.py renders Figures 1-3 from output/for-plots.csv.

Write top50.png, top50-without-trump-obama.png, service.png, and
ideology.png to output/. Report the denominators behind each comparison.
"""

import logging
import re

import matplotlib.pyplot as plt
import pandas as pd
from matplotlib.ticker import PercentFormatter
from screen_time import OUTPUT, SCORES

INK = "#233344"
ACCENT = "#096594"
GRAY = "#595959"
GRID = "#e1e6ea"
CHAMBERS = {"House": "House only", "Senate": "Senate only"}
plt.rcParams.update(
    {
        "font.size": 10,
        "text.color": INK,
        "axes.labelcolor": INK,
        "xtick.color": INK,
        "ytick.color": INK,
        "axes.spines.top": False,
        "axes.spines.right": False,
        "axes.spines.left": False,
        "axes.edgecolor": GRID,
        "axes.axisbelow": True,
        "grid.color": GRID,
        "grid.linewidth": 0.7,
        "ytick.major.size": 0,
        "xtick.major.size": 0,
        "savefig.dpi": 150,
    }
)


def read() -> pd.DataFrame:
    return pd.read_csv(OUTPUT / "for-plots.csv", dtype={"icpsr": str})


def display_name(name: str) -> str:
    return re.sub(r"\bMc([a-z])", lambda m: "Mc" + m[1].upper(), name.title())


# 1. All proposed IDs, including those with no supported service match.
def dots(
    table: pd.DataFrame, title: str, subtitle: str, filename: str
) -> None:
    service = "names" in table
    fig, ax = plt.subplots(figsize=(9, 4.7 if service else 13))
    fig.subplots_adjust(
        left=0.30,
        right=0.86,
        top=0.73 if service else 0.91,
        bottom=0.23 if service else 0.07,
    )
    fig.text(0.035, 0.97, title, fontsize=15, weight="bold", va="top")
    fig.text(0.035, 0.89 if service else 0.94, subtitle, va="top")
    y = range(len(table))
    ax.set_yticks(y, table.index)
    ax.tick_params(axis="y", pad=14 if not service else 44)
    ax.set_ylim(len(table) - 0.5, -0.5)
    ax.set_xlim(0, table.minutes.max() * 1.04)
    ax.xaxis.set_major_formatter("{x:,.0f}")
    ax.grid(axis="x")
    ax.hlines(y, 0, table.minutes, color=GRID, linewidth=1.2)
    ax.scatter(
        table.minutes, y, s=36 if service else 22, color=ACCENT, zorder=3
    )
    ax.set_xlabel("Estimated screen time (person-minutes)", labelpad=9)
    for column, position, label in (
        ("names", -0.04, "Names"),
        ("minutes", 1.19, "Minutes"),
    ):
        if column not in table:
            continue
        ax.text(
            position,
            1.02,
            label,
            ha="right",
            weight="bold",
            transform=ax.transAxes,
        )
        for i, value in enumerate(table[column]):
            ax.text(
                position,
                i,
                f"{value:,}",
                ha="right",
                va="center",
                transform=ax.get_yaxis_transform(),
            )
    if service:
        ax.axhline(len(table) - 1.5, color=GRAY, linewidth=0.7)
        fig.text(
            0.035,
            0.025,
            "A name’s total can include appearances outside the term. "
            "Each name counts once.",
        )
    fig.savefig(OUTPUT / filename)
    plt.close(fig)


def rankings(people: pd.DataFrame) -> None:
    assigned = people.dropna(subset=["icpsr"]).sort_values(
        ["minutes", "name"], ascending=[False, True]
    )
    for omit in [False, True]:
        pool = assigned
        if omit:
            pool = pool.loc[~pool.name.isin(["donald trump", "barack obama"])]
        top = pool.head(50).copy()
        top.index = top.name.map(display_name)
        subtitle = (
            f"Of {len(pool)} names with proposed IDs, these 50 account for "
            f"{top.minutes.sum() / pool.minutes.sum():.2%} of "
            f"{pool.minutes.sum():,} person-minutes."
        )
        logging.info(subtitle)
        dots(
            top,
            "Top 50 by screen time"
            + (" excluding Trump and Obama" if omit else ""),
            subtitle,
            "top50-without-trump-obama.png" if omit else "top50.png",
        )


def service_table(people: pd.DataFrame) -> pd.DataFrame:
    assigned = people.loc[people.icpsr.notna() | people.service.notna()]
    groups = assigned.service.replace(CHAMBERS).fillna("Unclassified")
    table = assigned.groupby(groups).minutes.agg(names="size", minutes="sum")
    matched = table.drop(index="Unclassified").sort_values(
        "minutes", ascending=False
    )
    return pd.concat([matched, table.loc[["Unclassified"]]])


def service_chart(people: pd.DataFrame) -> None:
    table = service_table(people)
    base = people.icpsr.notna().sum()
    added = table.names.sum() - base
    dots(
        table,
        "Screen time by federal office in the linked sample",
        f"{base} proposals + {added} additions  ·  "
        f"{table.minutes.sum():,} person-minutes"
        "  ·  January 2010 through August 1, 2020",
        "service.png",
    )


# 2. Compare weighting names equally with weighting them by screen minutes.
def score_summary(people: pd.DataFrame) -> pd.DataFrame:
    rows = []
    for measure, title in SCORES.items():
        sample = people.dropna(subset=[measure])
        distance = sample[measure].abs()
        rows.append(
            {
                "Score": title,
                "Names": len(sample),
                "Minutes": sample.minutes.sum(),
                "Mean absolute score": distance.mean(),
                "Minute-weighted": distance.dot(sample.minutes)
                / sample.minutes.sum(),
            }
        )
    return pd.DataFrame(rows).set_index("Score")


def ideology(people: pd.DataFrame) -> None:
    fig, axes = plt.subplots(3, 3, figsize=(11.4, 8.5), sharey=True)
    fig.subplots_adjust(
        left=0.08, right=0.97, top=0.81, bottom=0.12, hspace=0.67, wspace=0.17
    )
    fig.text(
        0.04,
        0.95,
        "How does screen time vary with ideology?",
        fontsize=16,
        weight="bold",
    )
    fig.text(
        0.04,
        0.91,
        "Each panel shows the share at or below each score "
        "among roster matches with a recorded score.",
    )
    groups = {None: "All roster matches", **CHAMBERS}
    for row, (measure, label) in enumerate(SCORES.items()):
        available = people.dropna(subset=[measure])
        limits = (-1, 1) if measure == "nominate_dim1" else (-2, 2)
        if not available[measure].between(*limits).all():
            raise ValueError(f"Scores outside the graph range for {measure}")
        for col, (service, label_name) in enumerate(groups.items()):
            ax = axes[row, col]
            sample = available
            if service:
                sample = available.loc[available.service.eq(service)]
            if not row:
                ax.set_title(label_name, fontsize=12, weight="bold", pad=22)
            ax.text(
                0.5,
                1.03,
                f"{len(sample)} names  ·  {sample.minutes.sum():,} minutes",
                ha="center",
                transform=ax.transAxes,
                fontsize=9,
            )
            ax.ecdf(
                sample[measure],
                color=GRAY,
                linestyle="--",
                linewidth=1.5,
                label="Share of names",
            )
            ax.ecdf(
                sample[measure],
                weights=sample.minutes.to_numpy(),
                color=ACCENT,
                linewidth=1.8,
                label="Share of screen minutes",
            )
            ax.set_xlabel(label)
            ax.set_ylabel("")
            ax.set_xlim(*limits)
            ax.set_ylim(0, 1.02)
            ax.set_yticks([0, 0.25, 0.5, 0.75, 1])
            ax.yaxis.set_major_formatter(PercentFormatter(1))
            ax.grid(axis="y")
    fig.legend(
        *axes[0, 0].get_legend_handles_labels(),
        loc="upper right",
        bbox_to_anchor=(0.985, 0.985),
        frameon=False,
    )
    fig.text(
        0.04,
        0.024,
        "House only and Senate only exclude names with multiple offices. "
        "Scores and samples differ across rows.",
    )
    fig.savefig(OUTPUT / "ideology.png")
    plt.close(fig)


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    data = read()
    rankings(data)
    service_chart(data)
    logging.info("%s", score_summary(data).round(3).to_string())
    ideology(data)
