# ANN-based MPPT in MATLAB/Simulink

![MATLAB](https://img.shields.io/badge/MATLAB-Simulink-0076A8)
![Deep Learning Toolbox](https://img.shields.io/badge/Deep%20Learning%20Toolbox-fitnet-E16737)
![Simscape Electrical](https://img.shields.io/badge/Simscape%20Electrical-PV%20%2B%20boost-4C9A2A)
![Data](https://img.shields.io/badge/data-CC%20BY%204.0-lightgrey)

A maximum power point tracker (MPPT) for a PV panel in which a small neural network sets the target voltage. The network reads irradiance and panel temperature and predicts Vmpp, the voltage at which the panel gives the most power. A PI controller holds the panel at that voltage through a boost converter. Its data is 13,473 real measurements from a 315 W panel.

| 0.43 V | 98 to 99% | 87.6 W to 167.0 W | 13,473 |
|:---:|:---:|:---:|:---:|
| mean error on days the network never saw | of the expected power in Simulink | load power under partial shade, without and with the shading rule | real panel measurements |

Course project for Introduction to Artificial Intelligence (Yapay Zekâya Giriş), Sakarya University of Applied Sciences, December 2026. File names and code comments are in Turkish; the file table below translates them.

## How it works

```mermaid
flowchart LR
    subgraph M["MATLAB, once"]
        D[("13,473 measurements")] --> T["fitnet training<br/>10 neurons"] --> G["gensim"]
    end
    subgraph S["Simulink, every 0.1 ms"]
        IN["Irradiance and<br/>temperature"] --> ANN["ANN block"]
        ANN -->|target voltage| PI["PI controller"]
        PI -->|duty cycle| PWM["PWM"] --> B["Boost converter"]
        PV["PV panel"] --> B --> L["50 Ω load"]
        PV -.->|measured voltage| PI
    end
    G --> ANN
```

The network is `fitnet(10, 'trainlm')`: two inputs, one hidden layer of 10 tansig neurons and a linear (purelin) output, 41 weights and biases in total. It is trained once in MATLAB. `gensim` then turns it into a Simulink block, and from there the controller only runs the 41 numbers forward every 0.1 ms.

![Simulink model](docs/simulink_model.png)

<details>
<summary>Inside the NNmppt block</summary>

The ANN gives the target voltage, the measured panel voltage goes through a first-order filter, and the PI controller turns the difference into a duty cycle.

![NNmppt block](docs/nnmppt_block.png)

</details>

## Files

| File | What it does |
|---|---|
| `ysa_egitim.m` | Trains the network (YSA = ANN, eğitim = training), tests it on held-out days, compares it with a simple formula, checks the shading rule on the data and builds the Simulink block |
| `golge_kural.m` | Checks the shading rule on the data only (gölge kuralı = shading rule). Needs `net` in the workspace |
| `golge_simulink_kur.m` | Builds `MPPT_golge.slx` from `MPPT.slx` (kur = build) |
| `MPPT.slx` | Main Simulink model |
| `MPPT_golge.slx` | Partial shading test model |
| `JaSolar_temiz_2.xlsx` | Dataset, cleaned copy (see below) |
| `trained_net.mat` | MATLAB workspace with the trained network (`net`) behind the results below |
| `docs/` | Images used in this README |

## Data

Measurements from a JA Solar JAM60S01-315/PR panel, published by TECNALIA on Zenodo ([doi:10.5281/zenodo.18306410](https://doi.org/10.5281/zenodo.18306410)) under CC BY 4.0.

![Dataset overview](docs/data_overview.png)

- 13,473 rows over 241 days between November 2024 and July 2025, one every 5 to 10 minutes
- Irradiance 100 to 1,371 W/m², panel temperature 0.4 to 66.8 °C, Vmpp 20.5 to 38.1 V
- Columns used: Tarih (date), Isinim (irradiance), PanelSicakligi (panel temperature), Vmpp, Impp, Pmpp

`JaSolar_temiz_2.xlsx` is not the original file. It is a cleaned copy with Turkish column names (temiz = clean). The original data is in the Zenodo record.

Rows from every fifth day of the month (5th, 10th, ..., 30th) are held out for testing: 2,631 rows the network never sees during training. The other days are split at random into 85% training and 15% validation, and validation is used for early stopping.

## Results

### Prediction on test days

![Test results](docs/test_results.png)

| Model | Mean absolute error | Max error | R |
|---|---|---|---|
| ANN, 10 neurons | 0.43 V | 12.1 V | 0.816 |
| Formula with 3 coefficients | 0.46 V | | 0.80 |

The formula is `Vmpp = 31.76 - 0.131*T + 0.72*ln(G)`, fitted by least squares on the training days (T in °C, G in W/m²). The relation between the inputs and Vmpp is smooth, so the formula comes close; the ANN has about 6% less error.

90% of test errors are within ±1 V. The five points far above the diagonal are partially shaded rows, and they cause the 12.1 V maximum (next section). Training stopped at epoch 12. Validation error was lowest at epoch 6, so those weights are kept. Training took 17 s.

### Simulink

![Simulink tests](docs/simulink_tests.png)

With irradiance steps from 200 to 1000 W/m², the panel delivered 98 to 99% of the power expected from the data, and the duty cycle settled within 0.1 to 0.2 s. With temperature steps at 1000 W/m², the network's target stayed within 0.17 V of the data average. The target fell 0.11 V per °C; the data falls 0.10 V per °C.

## Partial shading

When part of the panel is shaded, the irradiance sensor usually is not, so the network cannot see the shade. The panel has three cell groups, each with a bypass diode. With one group shaded, the real peak moves to about two thirds of the normal voltage (0.689 on average in the data), while the network keeps asking for the normal voltage.

43 rows (0.3%) are shaded, 5 of them on test days. They add only about 0.02 V to the mean error, but in the Simulink test below they cut the power by about 70%.

The fix is a simple rule between the network and the PI controller:

1. Expected power = network target × 0.00946 A per W/m² × irradiance.
2. If measured power is below 70% of expected, try 0.68 × network target.
3. Stay there if the power goes up, otherwise go back.
4. While at the lower voltage, retry the network's target about every 1.25 s to see whether the shade has gone.

![Shading test](docs/shading_test.png)

In `MPPT_golge.slx` the panel is split into three groups of 20 cells, each with a bypass diode. Irradiance is 1000 W/m² and temperature 25 °C. Group 1 gets 30% of the light between 1 s and 4 s.

| Load power | ANN only | ANN + rule |
|---|---|---|
| Before shade (0 to 1 s) | 293 W | 293 W |
| Shade, mean of 2 to 4 s | 87.6 W | 167.0 W |
| After shade | 293 W | 293 W |

With the rule on, the target drops to 0.68 × 32.6 = 22.2 V, the shaded group is bypassed and the power rises to about 185 W. The mean over 2 to 4 s is lower (167.0 W) because it includes one retry of the network's target.

On the data (test days):

| | ANN only | ANN + rule |
|---|---|---|
| Mean error | 0.431 V | 0.410 V |
| Max error | 12.11 V | 5.14 V |
| Error on shaded rows | 11.51 V | 0.89 V |

The rule caught all 5 shaded test rows and gave 30 false alarms in 2,626 normal rows. A false alarm costs one short try at the lower voltage.

<details>
<summary>Shading test model</summary>

Panel side: three PV blocks of 20 cells in series, each with a bypass diode.

![Shading model, panel side](docs/shading_model_panel.png)

The rule (`shadow_control`, a MATLAB Function block) sits between the ANN output and the PI controller. The constant `kural_acik` turns it on (1) or off (0).

![Shading rule block](docs/shading_rule_block.png)

</details>

## Running it

You need MATLAB with Simulink, Deep Learning Toolbox and Simscape Electrical (for the PV Array block). `corr` in `ysa_egitim.m` uses Statistics and Machine Learning Toolbox.

1. Set this folder as the MATLAB current folder. The scripts read their files from it.
2. Run `ysa_egitim.m` to train (`rng(0)` makes the run repeatable), or `load trained_net.mat` to use the network behind the results above. `ysa_egitim.m` ends with `gensim`, which opens a new model containing the network block; `MPPT.slx` already has one.
3. Open `MPPT.slx` and run it.
4. To check the shading rule on the data, run `golge_kural.m` after step 2.
5. For the shading test in Simulink, run `golge_simulink_kur.m`, then run `MPPT_golge.slx` (6 s). Inside the NNmppt block, set the constant `kural_acik` to 1 to turn the rule on or 0 to turn it off.

## Limitations

- The network only sees irradiance and temperature, so shading needs the extra rule.
- The 0.68 factor assumes exactly one of the three groups is shaded. With two groups shaded the peak moves to about one third.
- The rule's first decision can be wrong. It records the power while it is still falling (about 204 W), so the 185 W at the lower voltage looks worse and it goes back once before it settles. You can see this between 1 s and 1.5 s in the shading plot.
- The rule notices the end of the shade only on its periodic retries, up to about 1.25 s late. Each retry spends about 0.25 s at low power.
- The rule reads power at the load (Vbus² / 50 Ω). A real device would measure and filter panel power instead.
- The load is a fixed 50 Ω resistor, so its voltage moves with the light (54 to 121 V). A real system would charge a battery or feed an inverter.
- A boost converter only steps up. With this load the target cannot be held below about 70 W/m².

## Author

Yusuf Kerem Yayla, Electrical and Electronics Engineering, Sakarya University of Applied Sciences.

Dataset: TECNALIA, [doi:10.5281/zenodo.18306410](https://doi.org/10.5281/zenodo.18306410), CC BY 4.0.
