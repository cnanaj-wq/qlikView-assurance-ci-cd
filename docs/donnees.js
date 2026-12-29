// Fichier généré par scripts/generer_demo.py : ne pas modifier à la main.
window.DEMO = {
  "primes": [
    {
      "ID_Prime": "P001",
      "ID_Contrat": "C001",
      "Date_Emission": "01/01/2026",
      "Debut_Couverture": "01/01/2026",
      "Fin_Couverture": "31/03/2026",
      "Montant_Prime": "300",
      "Statut_Emission": "Emise"
    },
    {
      "ID_Prime": "P002",
      "ID_Contrat": "C001",
      "Date_Emission": "01/04/2026",
      "Debut_Couverture": "01/04/2026",
      "Fin_Couverture": "30/06/2026",
      "Montant_Prime": "300",
      "Statut_Emission": "Emise"
    },
    {
      "ID_Prime": "P003",
      "ID_Contrat": "C002",
      "Date_Emission": "15/06/2026",
      "Debut_Couverture": "01/07/2026",
      "Fin_Couverture": "31/12/2026",
      "Montant_Prime": "240",
      "Statut_Emission": "Emise"
    },
    {
      "ID_Prime": "P004",
      "ID_Contrat": "C003",
      "Date_Emission": "01/01/2026",
      "Debut_Couverture": "01/01/2026",
      "Fin_Couverture": "31/12/2026",
      "Montant_Prime": "600",
      "Statut_Emission": "Emise"
    },
    {
      "ID_Prime": "P005",
      "ID_Contrat": "C004",
      "Date_Emission": "",
      "Debut_Couverture": "01/04/2026",
      "Fin_Couverture": "30/06/2026",
      "Montant_Prime": "150",
      "Statut_Emission": "Non emise"
    },
    {
      "ID_Prime": "P006",
      "ID_Contrat": "C005",
      "Date_Emission": "01/01/2026",
      "Debut_Couverture": "01/01/2026",
      "Fin_Couverture": "30/06/2026",
      "Montant_Prime": "240",
      "Statut_Emission": "Emise"
    },
    {
      "ID_Prime": "P007",
      "ID_Contrat": "C006",
      "Date_Emission": "01/01/2026",
      "Debut_Couverture": "01/01/2026",
      "Fin_Couverture": "30/06/2026",
      "Montant_Prime": "120",
      "Statut_Emission": "Emise"
    },
    {
      "ID_Prime": "P008",
      "ID_Contrat": "C005",
      "Date_Emission": "",
      "Debut_Couverture": "01/06/2026",
      "Fin_Couverture": "30/06/2026",
      "Montant_Prime": "200",
      "Statut_Emission": "Non emise"
    }
  ],
  "reference": {
    "lignes": 8,
    "centimes": {
      "PRIMES EMISES": 180000,
      "PRIMES ACQUISES": 160753,
      "PENA": 54247,
      "PANE": 35000
    }
  },
  "livraisons": [
    {
      "debut": "2026-12-26T18:00:54Z",
      "env": {
        "DEV": false
      }
    },
    {
      "debut": "2026-12-26T21:57:02Z",
      "env": {
        "DEV": true
      }
    },
    {
      "debut": "2026-12-26T22:05:25Z",
      "env": {
        "DEV": true,
        "UAT": true,
        "PPROD": true,
        "PROD": true
      }
    },
    {
      "debut": "2026-12-26T22:57:26Z",
      "env": {
        "DEV": true
      }
    },
    {
      "debut": "2026-12-26T23:25:07Z",
      "env": {
        "DEV": false
      }
    },
    {
      "debut": "2026-12-26T23:50:00Z",
      "env": {
        "DEV": false
      }
    },
    {
      "debut": "2026-12-27T00:04:08Z",
      "env": {
        "DEV": false
      }
    },
    {
      "debut": "2026-12-27T12:37:06Z",
      "env": {
        "DEV": true
      }
    },
    {
      "debut": "2026-12-27T13:06:17Z",
      "env": {
        "DEV": true
      }
    },
    {
      "debut": "2026-12-27T13:12:42Z",
      "env": {
        "DEV": true,
        "UAT": true
      }
    },
    {
      "debut": "2026-12-27T13:21:34Z",
      "env": {
        "DEV": true,
        "UAT": true,
        "PPROD": true
      }
    },
    {
      "debut": "2026-12-27T14:17:49Z",
      "env": {
        "DEV": true,
        "UAT": true,
        "PPROD": true,
        "PROD": true
      }
    },
    {
      "debut": "2026-12-27T14:38:10Z",
      "env": {
        "DEV": true
      }
    },
    {
      "debut": "2026-12-27T14:43:53Z",
      "env": {
        "DEV": true,
        "UAT": true,
        "PPROD": true,
        "PROD": true
      }
    }
  ],
  "promotion": [
    {
      "env": "DEV",
      "job": "1 min 19 s",
      "etl": "8,1 s",
      "reporting": "8,9 s",
      "dq": "6/6"
    },
    {
      "env": "UAT",
      "job": "1 min 19 s",
      "etl": "8,2 s",
      "reporting": "8,8 s",
      "dq": "6/6"
    },
    {
      "env": "PPROD",
      "job": "1 min 14 s",
      "etl": "8,6 s",
      "reporting": "8,8 s",
      "dq": "6/6"
    },
    {
      "env": "PROD",
      "job": "1 min 17 s",
      "etl": "8,3 s",
      "reporting": "8,9 s",
      "dq": "6/6"
    }
  ]
};
