class_name EconomyDef
extends Resource
## The money side of a career in one file you can open in the Inspector: part prices, repairs,
## the tow, Seu Dito's tab and what the street pays. Game reads it as data/economy/economia.tres.
## Job pay lives in each MissionDef; car and weapon list prices in CarSpecs / Arsenal, scaled here.
## Campaign options (Game.campaign) multiply on top of this: this file is the Normal balance.

@export_group("Garage")
@export var upgrade_price: Array[int] = [0, 2500, 5000, 8500]   ## per part tier 1..4 (tier 1 is stock)
@export_range(0.0, 0.9, 0.05) var salvage_discount := 0.6          ## a matching salvaged part takes this off
@export var repair_per_point := 7                                   ## Cr$ per condition point above the gambiarra
@export_range(0.0, 100.0, 1.0) var gambiarra_floor := 60.0          ## the free patch-up after each job
@export var tow_fee := 500                                          ## when the car is totalled...
@export var tow_per_tier := 250                                     ## ...plus this per tier
@export_range(0.1, 3.0, 0.05) var weapon_price_mult := 1.0          ## on Arsenal list prices (weapons, Mk, reforço)
@export_range(0.1, 3.0, 0.05) var car_price_mult := 1.0             ## on the car lot's prices

@export_group("Seu Dito's tab")
@export var debt_start := 4000
@export var instalment := 700
@export var debt_every := 3                                         ## days between instalments
@export_range(0.0, 0.5, 0.01) var debt_interest := 0.10            ## added when one is missed

@export_group("Street money")
@export_range(0.0, 3.0, 0.05) var pay_mult := 1.0                   ## on every job's pay and bonus
@export_range(0.0, 3.0, 0.05) var scrap_mult := 0.35                ## loose panels and scrap crates
@export var takedown_pay := 100                                     ## per takedown, plus 50 per tier
@export var timed_bonus_per_s := 15                                 ## each second left on a timed job
@export var escort_bonus := 1200                                    ## at full health of the escorted car
@export var escort_kill_bonus := 300                                ## per hunter killed on an escort

