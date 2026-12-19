"""Customer calls and quotes module (v1).

Self-contained: reads customers.json, never touches other game files.
Port this to GDScript or C# when the engine is known; the logic is simple on purpose.
"""
import json
import random


class CustomerCallSystem:
    def __init__(self, data_path="customers.json", seed=None):
        with open(data_path, encoding="utf-8") as f:
            data = json.load(f)
        self.settings = data["settings"]
        self.customers = {c["id"]: c for c in data["customers"]}
        self.rng = random.Random(seed)
        self.reputation = self.settings["reputation_start"]
        self.patience = {cid: c["patience"] for cid, c in self.customers.items()}
        self._active_calls = {}
        self._jobs = {}
        self._call_counter = 1
        self._job_counter = 1
        self._last_customer = None

    # ---- helpers -------------------------------------------------------
    @staticmethod
    def _true_total(customer):
        return customer["true_cost"]["parts"] + customer["true_cost"]["labor"]

    def _change_reputation(self, delta):
        low = self.settings["reputation_min"]
        high = self.settings["reputation_max"]
        self.reputation = max(low, min(high, self.reputation + delta))

    def _office_estimate(self, customer):
        total = self._true_total(customer)
        error = 1.0 - customer["symptom_accuracy"]
        shift = self.rng.uniform(-0.4 * error, 0.4 * error)
        center = total * (1.0 + shift)
        spread = self.settings["quote_variance"]
        return {"low": round(center * (1 - spread)), "high": round(center * (1 + spread))}

    def _max_acceptable(self, customer):
        total = self._true_total(customer)
        rep_factor = 1.0 + (self.reputation - 50) / 200.0 * customer["trust_weight"]
        return total * customer["price_tolerance"] * rep_factor

    # ---- the four calls the main game makes ----------------------------
    def get_reputation(self):
        return self.reputation

    def get_next_call(self):
        busy = {c["customer_id"] for c in self._active_calls.values()}
        busy |= {j["customer_id"] for j in self._jobs.values()}
        pool = [cid for cid in self.customers if self.patience[cid] > 0 and cid not in busy]
        if len(pool) > 1 and self._last_customer in pool:
            pool.remove(self._last_customer)
        if not pool:
            return None
        cid = self.rng.choice(pool)
        self._last_customer = cid
        customer = self.customers[cid]
        call = {
            "call_id": "call_%d" % self._call_counter,
            "customer_id": cid,
            "name": customer["name"],
            "vehicle": customer["vehicle"],
            "call_lines": list(customer["call_lines"]),
            "office_estimate": self._office_estimate(customer),
        }
        self._call_counter += 1
        self._active_calls[call["call_id"]] = call
        return call

    def make_quote(self, call_id, amount):
        call = self._active_calls.pop(call_id, None)
        if call is None:
            raise ValueError("Unknown or already-answered call: %s" % call_id)
        customer = self.customers[call["customer_id"]]
        accepted = amount > 0 and amount <= self._max_acceptable(customer)
        if not accepted:
            self.patience[customer["id"]] -= 1
            return {"accepted": False, "agreed_price": 0,
                    "reply_line": customer["replies"]["too_high"], "job": None}
        job = {
            "job_id": "job_%d" % self._job_counter,
            "customer_id": customer["id"],
            "vehicle": customer["vehicle"],
            "true_fault": customer["true_fault"],
            "agreed_price": amount,
        }
        self._job_counter += 1
        self._jobs[job["job_id"]] = job
        return {"accepted": True, "agreed_price": amount,
                "reply_line": customer["replies"]["accepted"], "job": job}

    def skip_call(self, call_id):
        call = self._active_calls.pop(call_id, None)
        if call is None:
            raise ValueError("Unknown or already-answered call: %s" % call_id)
        customer = self.customers[call["customer_id"]]
        self.patience[customer["id"]] -= 1
        penalty = max(1, round(self.settings["skip_reputation_penalty"] * customer["trust_weight"]))
        self._change_reputation(-penalty)
        return {"reputation_delta": -penalty, "reply_line": customer["replies"]["skipped"]}

    def resolve_job(self, job_id, outcome):
        job = self._jobs.pop(job_id, None)
        if job is None:
            raise ValueError("Unknown or already-resolved job: %s" % job_id)
        customer = self.customers[job["customer_id"]]
        true_total = self._true_total(customer)
        actual_cost = true_total + outcome.get("extra_cost", 0)
        profit = job["agreed_price"] - actual_cost
        delta = round((outcome["fix_quality"] - 0.5) * 6 * customer["trust_weight"])
        if job["agreed_price"] > 1.5 * true_total:
            delta -= 2
        self._change_reputation(delta)
        return {"payout": job["agreed_price"], "profit": profit, "reputation_delta": delta}
