# Orbital Decay of GLONASS Satellites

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

Running `Compare_GLONASS_Satellites.m` as configured in MATLAB R2025a (30 days, `h0 = 1500 km`):

| Scenario | GLONASS-M | GLONASS-K | GLONASS-K2 |
|---|---|---|---|
| Quiet Sun | −2.87 km | −2.87 km | −2.87 km |
| Storm | −2.87 km | −2.87 km | −2.87 km |

(Russian console output of the script, `Δh = -2.87 км`, identical in all six runs.)

This is a **null result**, and it is the most informative thing the exercise produced. A 50 % change in
ballistic coefficient (`B = 0.0155` vs `0.0235`) and a 3.5× change in solar flux both leave the altitude
loss untouched, because at 1500 km NRLMSISE-00 returns a density of order `10⁻¹⁶ kg/m³` — the model is
extrapolating well past its 1000 km ceiling, and the drag acceleration `½·B·ρ·v²` integrates to nothing
over 30 days. The `−2.87 km` shared by all six runs is not drag at all: it is the offset from the
initial "circular" state settling under J2.

So the project's real conclusion is methodological: **a ballistic-coefficient comparison is only
meaningful where the atmosphere is dense enough to integrate**, i.e. the 400–800 km band. The code
already supports that — `h0` is a single line at the top of the main script — and rerunning it there is
the correct next step rather than re-tuning anything else.

## Limitations — read before citing numbers

1. **The configured altitude sits outside the density model's validity.** NRLMSISE-00 is valid from
   0 to 1000 km; the script starts at `h0 = 1500 km`, so every call issues
   *"altitudes entered were outside of the range of 0 to 1,000,000 meters"* and returns an extrapolated
   density of order `10⁻¹⁶ kg/m³`. The physics is therefore evaluated in extrapolation territory, and
   the resulting `Δh` should be treated as an artefact of that extrapolation rather than a prediction.
   Lowering `h0` to 400–800 km is a one-line change in the main script and immediately makes the
   comparison meaningful.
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
