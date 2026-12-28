"""compare_review.py prints the sample and score comparisons in review.md.

Hold screen minutes fixed. Separate the changes due to the identity
review from the change due to the FEC crosswalk in DIME.
"""

import logging

from figures import score_summary, service_table
from screen_time import build

if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    for label, review, fec in [
        ("Original proposals", False, False),
        ("Broadcast review", True, False),
        ("Broadcast review and FEC lookup", True, True),
    ]:
        data = build(reviewed=review, use_fec=fec)
        logging.info("\n%s\n%s", label, service_table(data))
        proposed = data.icpsr.notna()
        linked = data.service.notna()
        for group, mask in [
            ("Original proposals", proposed),
            ("Proposals and additions", proposed | linked),
            ("Roster matches", linked),
        ]:
            minutes = data.loc[mask, "minutes"]
            logging.info(
                "%s | %s names | %s minutes | top 50 share %.2f%%",
                group,
                len(minutes),
                f"{minutes.sum():,}",
                100 * minutes.nlargest(50).sum() / minutes.sum(),
            )
        logging.info("%s", score_summary(data).round(3).to_string())
