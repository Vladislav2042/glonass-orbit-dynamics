# Orbital Decay of GLONASS Satellites

**English** | [Русский](README.ru.md)

Numerical propagation of three GLONASS satellite types over 30 days, comparing the altitude loss
caused by atmospheric drag under two solar-activity scenarios.

The question the project answers: **how much does the ballistic coefficient of a satellite matter for
long-term orbit decay, and how strongly does that depend on the state of the Sun?**

## Physics

The state vector `[r, v]` is propagated with a right-hand side built from three terms:

```
a = -mu/r³ · r                     point-mass gravity
  + J2 term                        oblateness of the Earth
  - ½·B·ρ·|v|·v                    aerodynamic drag
```

* **Constants:** `mu = 398600.4418 km³/s²`, `R_E = 6378.14 km`, `J2 = 1.08263·10⁻³`.
* **Drag:** `B = C_d·A/m` is the ballistic coefficient, `C_d = 2.2`.
* **Density:** `ρ` comes from **NRLMSISE-00** (`atmosnrlmsise00`, MATLAB Aerospace Toolbox), evaluated
  at a fixed geodetic point — latitude 64.8°, longitude 0°, day 200 of 2026 — with the universal time
  advancing from noon (`UT0 = 43200 s`), so the diurnal density variation is included.
* **Integrator:** `ode113` with `RelTol = AbsTol = 1e-8`, 30 days of simulated time.

The density is a function of altitude, local time and solar flux, which is what makes the two
scenarios below produce different decay rates from identical initial conditions.

## Satellites

| Satellite | Mass, kg | `B`, m²/kg | `C_d·A`, m² |
|---|---|---|---|
| GLONASS-M | 1415 | 0.0155 | 21.9 |
| GLONASS-K | 935 | 0.0235 | 22.0 |
| GLONASS-K2 | 1800 | 0.0159 | 28.6 |

The ballistic coefficients are taken from the satellite tables; GLONASS-K is the lightest, so with a
similar frontal area it has the largest `B` and should decay fastest.

## Solar activity scenarios

| Scenario | `f107A` | `f107D` | `ap` |
|---|---|---|---|
| Quiet Sun | 70 | 70 | 4 |
| Storm / flare | 250 | 250 | 50 |

These three indices are exactly what NRLMSISE-00 consumes: `f107A` and `f107D` are the 81-day average
and daily F10.7 solar radio flux, `ap` is the geomagnetic index. Solar maximum inflates the
thermosphere, so the same altitude sees a much higher density — the point of comparing the two.

## Layout

```
glonass-orbit-dynamics/
├─ src/
│  ├─ Compare_GLONASS_Satellites.m  # main script: scenarios × satellites, plots altitude vs time
│  ├─ orbit_dynamics.m              # ODE right-hand side: gravity + J2 + drag
│  ├─ Stage0_InitialConditions.m    # initial conditions for the three satellite types
│  └─ density_test.m                # single-point NRLMSISE-00 density probe
└─ lib/
   └─ sv_from_coe.m                 # COE → state vector (see attribution below)
```

## How to run

MATLAB with the **Aerospace Toolbox** (NRLMSISE-00 lives there).

```matlab
cd glonass-orbit-dynamics
addpath(genpath(pwd))
Compare_GLONASS_Satellites     % runs both scenarios for all three satellites, plots the results
```

Initial conditions only (fast, no propagation):

```matlab
Stage0_InitialConditions
```

Single density probe:

```matlab
density_test
```

## Results

### As configured (`h0 = 1500 km`, 30 days)

| Scenario | GLONASS-M | GLONASS-K | GLONASS-K2 |
|---|---|---|---|
| Quiet Sun | −2.87 km | −2.87 km | −2.87 km |
| Storm | −2.87 km | −2.87 km | −2.87 km |

Identical in all six runs — a null result, and not because the propagation is broken (see the fix
below): at 1500 km NRLMSISE-00 is extrapolating past its 1000 km ceiling and returns
`ρ ≈ 10⁻¹⁶ kg/m³`, so `½·B·ρ·v²` integrates to nothing over 30 days whatever `B` is. The `−2.87 km`
shared by all six runs is the offset from the initial "circular" state settling under J2, not drag.

### At an altitude inside the model's validity (`h0 = 400 km`, 5 days)

Same code, only `h0` and `T_total` changed, run in MATLAB R2025a:

| Scenario | GLONASS-M (B = 0.0155) | GLONASS-K (B = 0.0235) | GLONASS-K2 (B = 0.0159) |
|---|---|---|---|
| Quiet Sun | −2.11 km | −2.23 km | −2.12 km |
| Storm | −5.70 km | −8.03 km | −5.81 km |

Here the physics behaves as expected:

* GLONASS-K, with the largest ballistic coefficient, decays fastest in **both** scenarios;
* GLONASS-M and GLONASS-K2 differ by less than 0.02 km, consistent with their `B` differing by only
  2.5 %;
* the storm scenario roughly triples the loss (GLONASS-K: −2.23 → −8.03 km), because the density at
  400 km rises by more than an order of magnitude (`7.7·10⁻¹³` → `1.4·10⁻¹¹ kg/m³` for
  `ap = 4 → 50`).

That is the comparison the project set out to make — and it only appears once the initial altitude is
brought into the range where the density model is meaningful.

## Bug found and fixed

The original `orbit_dynamics.m` computed the drag acceleration in SI units but added it to a derivative
expressed in **km/s²**:

```matlab
a_drag = -0.5 * B * rho * v_mag * v;     % rho in kg/m³, v in km/s -> m/s², not km/s²
```

With `v` in km/s the expression comes out 1000× too small, so drag contributed essentially nothing and
every satellite returned the same `Δh`. The fixed line carries the conversion explicitly:

```matlab
a_drag = -0.5 * B * rho * v_mag * v * 1000;   % m/s² -> km/s²
```

This is the difference between the null result above and the 400 km table: same model, same integrator,
working drag. It was found by re-running the script and noticing that a 50 % change in `B` produced a
0.00 km change in `Δh`.

## Limitations — read before citing numbers

1. **The configured altitude sits outside the density model's validity.** NRLMSISE-00 is valid from
   0 to 1000 km; the script starts at `h0 = 1500 km`, so every call issues
   *"altitudes entered were outside of the range of 0 to 1,000,000 meters"* and returns an extrapolated
   density of order `10⁻¹⁶ kg/m³`. At that density no drag model matters, which is why the configured
   run is degenerate. The 400 km table above is the same code inside the valid range.
2. **The density is sampled at one fixed geodetic point**, not along the satellite's ground track — the
   model sees a fixed latitude/longitude while the satellite actually circles the Earth every ~2 hours.
   Diurnal variation is included through the UT argument, latitudinal variation is not.
3. **`B` is constant** — no attitude, no solar-panel orientation, no lift.
4. **No third-body attraction, no solar radiation pressure, no higher-order harmonics** beyond J2.
5. The warning storm above also costs time: with warnings enabled, MATLAB formats a message on every
   ODE function evaluation. Run with `warning('off','all')` if you only want the numbers.

## Attribution

`lib/sv_from_coe.m` is **Algorithm 4.5** from H. D. Curtis, *Orbital Mechanics for Engineering
Students* (transformation from classical orbital elements to the state vector), and it is included
because `Stage0_InitialConditions.m` calls it. It is textbook material, not original code.

The rest of the Curtis course toolbox that accompanied this project — `coe_from_sv.m` (Algorithm 4.1),
`kepler_U.m` (Algorithm 3.3), `rv_from_r0v0.m` (Algorithm 3.4), `f_and_g.m`, `fDot_and_gDot.m` and the
`J2_perturbation.m` demo — is **not** included: the GLONASS pipeline does not use it, and those files
depend on Stumpff helpers (`stumpC`, `stumpS`) that were not part of the folder.

## Stack

MATLAB R2025a · Aerospace Toolbox (NRLMSISE-00) · `ode113`
