"""Standalone test: needs no game build. Run with: python test_calls.py"""
from customer_calls import CustomerCallSystem


def main():
    system = CustomerCallSystem("customers.json", seed=7)
    start_rep = system.get_reputation()

    # 1. A call comes in and has the expected shape.
    call = system.get_next_call()
    assert call and call["call_lines"] and call["office_estimate"]["low"] <= call["office_estimate"]["high"]
    customer = system.customers[call["customer_id"]]
    true_total = customer["true_cost"]["parts"] + customer["true_cost"]["labor"]
    print("CALL from %s (%s)" % (call["name"], call["vehicle"]))
    for line in call["call_lines"]:
        print('  "%s"' % line)
    est = call["office_estimate"]
    print("  Office estimate: $%d - $%d (hidden true cost: $%d)" % (est["low"], est["high"], true_total))

    # 2. A wildly high quote is rejected and uses up patience.
    before = system.patience[call["customer_id"]]
    result = system.make_quote(call["call_id"], true_total * 10)
    assert not result["accepted"] and system.patience[call["customer_id"]] == before - 1
    print("Too-high quote rejected: %s" % result["reply_line"])

    # 3. A fair quote is accepted, and the job resolves with sensible math.
    call = None
    while call is None:
        call = system.get_next_call()
    customer = system.customers[call["customer_id"]]
    true_total = customer["true_cost"]["parts"] + customer["true_cost"]["labor"]
    result = system.make_quote(call["call_id"], true_total)
    assert result["accepted"], "A quote equal to the true cost should be accepted"
    job = result["job"]
    outcome = system.resolve_job(job["job_id"], {"fault_found": True, "fix_quality": 1.0, "extra_cost": 0})
    assert outcome["profit"] == 0 and outcome["reputation_delta"] > 0
    print("Fair quote accepted, job done: %s" % outcome)

    # 4. Skipping costs reputation and patience; customers eventually stop calling.
    system2 = CustomerCallSystem("customers.json", seed=1)
    for _ in range(50):
        c = system2.get_next_call()
        if c is None:
            break
        system2.skip_call(c["call_id"])
    assert system2.get_next_call() is None, "Everyone should run out of patience"
    assert system2.get_reputation() >= 0
    print("After skipping everyone: no more calls, reputation %d" % system2.get_reputation())

    # 5. Bad calls are caught.
    try:
        system.skip_call("call_does_not_exist")
        raise AssertionError("Should have raised")
    except ValueError:
        pass

    assert system.get_reputation() != start_rep
    print("All tests passed.")


if __name__ == "__main__":
    main()
