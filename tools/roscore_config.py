"""Authoritative ISA/width selection for generated RoSCore experiments."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
# Extend this registry only when decode, execution, software and tests exist.
EXTENSIONS = {"M": "EnableM", "Zba": "EnableZba", "Zbb": "EnableZbb"}
ISAS = tuple("rv32i" + ("m" if m else "") + ("_zba" if a else "") + ("_zbb" if b else "")
             for m in (False, True) for a in (False, True) for b in (False, True))


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def fingerprint(value):
    data = json.dumps(value, sort_keys=True, separators=(",", ":")).encode()
    return hashlib.sha256(data).hexdigest()


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key: {key}")
        result[key] = value
    return result


def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8"), object_pairs_hook=unique_object)


def validate(config):
    if not isinstance(config, dict):
        raise ValueError("configuration must be a JSON object")
    allowed = {"schema", "name", "physical_lanes", "extensions", "second_lane"}
    if set(config) - allowed:
        raise ValueError(f"unknown configuration keys: {sorted(set(config) - allowed)}")
    if type(config.get("schema")) is not int or config["schema"] != 1:
        raise ValueError("schema must be integer 1")
    if not isinstance(config.get("name"), str) or not re.fullmatch(r"[a-z0-9_]{1,64}", config["name"]):
        raise ValueError("name must contain 1..64 lowercase letters, digits or underscores")
    lanes = config.get("physical_lanes")
    if type(lanes) is not int or lanes not in (1, 2):
        raise ValueError("physical_lanes must be integer 1 or 2")
    extensions = config.get("extensions")
    if isinstance(extensions, dict):
        extensions = {"Zbb": False, **extensions}
    if not isinstance(extensions, dict) or set(extensions) != set(EXTENSIONS):
        raise ValueError("extensions must explicitly select supported M and Zba, with optional Zbb")
    if any(type(value) is not bool for value in extensions.values()):
        raise ValueError("extension selections must be JSON true or false")
    defaults = {name: extensions[name] and lanes == 2 for name in ("Zba", "Zbb")}
    second = config.get("second_lane", defaults)
    if isinstance(second, dict):
        second = {"Zbb": defaults["Zbb"], **second}
    if not isinstance(second, dict) or set(second) != set(defaults):
        raise ValueError("second_lane supports Zba and Zbb")
    for name, enabled in second.items():
        if type(enabled) is not bool or (enabled and not defaults[name]):
            raise ValueError(f"{name} in lane 1 requires two lanes and the global extension")
    return {"schema": 1, "name": config["name"], "physical_lanes": lanes,
            "extensions": dict(extensions), "second_lane": dict(second)}


def load(path):
    return validate(read_json(path))


def isa(config):
    return "rv32i" + ("m" if config["extensions"]["M"] else "") + (
        "_zba" if config["extensions"]["Zba"] else "") + ("_zbb" if config["extensions"]["Zbb"] else "")


def parameters(config):
    return {"PhysicalLanes": config["physical_lanes"],
            **{parameter: int(config["extensions"][name]) for name, parameter in EXTENSIONS.items()},
            "ZbaSecondLane": int(config["second_lane"]["Zba"]),
            "ZbbSecondLane": int(config["second_lane"]["Zbb"])}


def sources():
    return {path.relative_to(ROOT).as_posix(): digest(path)
            for path in sorted((ROOT / "rtl").rglob("*"))
            if path.suffix in (".v", ".vh")}


def identity(config):
    rtl = sources()
    hardware = parameters(config)
    return {"configuration": config, "isa": isa(config), "abi": "ilp32",
            "parameters": hardware, "rtl_sha256": rtl,
            "design_id": fingerprint({"parameters": hardware, "rtl": rtl}),
            "frontend": "two-word synchronous fetch, IF4, target replay",
            "instruction_bytes": 16384, "data_bytes": 32768, "clock_hz": 50000000}


def verify(directory):
    directory = Path(directory).resolve()
    lock = read_json(directory / "config.lock.json")
    if lock.get("format") != "ROSCORE_CONFIG_1":
        raise ValueError("unsupported selection manifest")
    actual = identity(validate(lock["configuration"]))
    for key, value in actual.items():
        if lock.get(key) != value:
            raise ValueError(f"selection differs from current RTL or configuration: {key}")
    for relative, expected in lock["generated_files"].items():
        path = (directory / relative).resolve()
        if not path.is_relative_to(directory) or digest(path) != expected:
            raise ValueError(f"generated file changed: {relative}")
    return lock
