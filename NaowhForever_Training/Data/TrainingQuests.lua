-- TrainingQuests.lua: where the quest that teaches a spell starts, for each race, from What's Training's list (MIT, Sveng).
local ns = _G.NaowhForever

ns.TrainingQuests = {
    [71] = {
        { races = { 2, 6, 8 }, areas = { 17 }, quests = { 1498 } },
        { races = { 5 }, areas = { 85 }, quests = { 1819 } },
        { races = { 1 }, areas = { 1519 }, quests = { 1665 } },
        { races = { 3, 7 }, areas = { 1537 }, quests = { 1678 } },
        { races = { 4 }, areas = { 1657 }, quests = { 1683 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94003 } },
    },
    [355] = {
        { races = { 2, 6, 8 }, areas = { 17 }, quests = { 1498 } },
        { races = { 5 }, areas = { 85 }, quests = { 1819 } },
        { races = { 1 }, areas = { 1519 }, quests = { 1665 } },
        { races = { 3, 7 }, areas = { 1537 }, quests = { 1678 } },
        { races = { 4 }, areas = { 1657 }, quests = { 1683 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94003 } },
    },
    [7386] = {
        { races = { 2, 6, 8 }, areas = { 17 }, quests = { 1498 } },
        { races = { 5 }, areas = { 85 }, quests = { 1819 } },
        { races = { 1 }, areas = { 1519 }, quests = { 1665 } },
        { races = { 3, 7 }, areas = { 1537 }, quests = { 1678 } },
        { races = { 4 }, areas = { 1657 }, quests = { 1683 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94003 } },
    },
    [2458] = {
        { races = { 1, 2, 3, 4, 5, 6, 7, 8, 95, 96 }, areas = { 17 }, quests = { 1719 } },
    },
    [20252] = {
        { races = { 1, 2, 3, 4, 5, 6, 7, 8, 95, 96 }, areas = { 17 }, quests = { 1719 } },
    },
    [7328] = {
        { races = { 3 }, areas = { 1537 }, quests = { 1785 } },
        { races = { 1 }, areas = { 1519 }, quests = { 1788 } },
        { races = { 5 }, areas = { 85 }, quests = { 94441 } },
    },
    [1515] = {
        { races = { 2, 8 }, areas = { 14 }, quests = { 6082 } },
        { races = { 6 }, areas = { 215 }, quests = { 6088 } },
        { races = { 3 }, areas = { 1 }, quests = { 6085 } },
        { races = { 4 }, areas = { 141 }, quests = { 6102 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94013 } },
        { races = { 1 }, areas = { 12 }, quests = { 94864 } },
    },
    [883] = {
        { races = { 2, 8 }, areas = { 14 }, quests = { 6081 } },
        { races = { 6 }, areas = { 215 }, quests = { 6089 } },
        { races = { 3 }, areas = { 1 }, quests = { 6086 } },
        { races = { 4 }, areas = { 141 }, quests = { 6103 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94050 } },
        { races = { 1 }, areas = { 12 }, quests = { 94793 } },
    },
    [2641] = {
        { races = { 2, 8 }, areas = { 14 }, quests = { 6081 } },
        { races = { 6 }, areas = { 215 }, quests = { 6089 } },
        { races = { 3 }, areas = { 1 }, quests = { 6086 } },
        { races = { 4 }, areas = { 141 }, quests = { 6103 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94050 } },
        { races = { 1 }, areas = { 12 }, quests = { 94793 } },
    },
    [6991] = {
        { races = { 2, 8 }, areas = { 14 }, quests = { 6081 } },
        { races = { 6 }, areas = { 215 }, quests = { 6089 } },
        { races = { 3 }, areas = { 1 }, quests = { 6086 } },
        { races = { 4 }, areas = { 141 }, quests = { 6103 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94050 } },
        { races = { 1 }, areas = { 12 }, quests = { 94793 } },
    },
    [982] = {
        { races = { 2, 8 }, areas = { 14 }, quests = { 6081 } },
        { races = { 6 }, areas = { 215 }, quests = { 6089 } },
        { races = { 3 }, areas = { 1 }, quests = { 6086 } },
        { races = { 4 }, areas = { 141 }, quests = { 6103 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94050 } },
        { races = { 1 }, areas = { 12 }, quests = { 94793 } },
    },
    [2842] = {
        { races = { 1, 3, 4, 7, 95 }, areas = { 1519 }, quests = { 2359 } },
        { races = { 2, 5, 8 }, areas = { 1637 }, quests = { 2480 } },
    },
    [13908] = {
        { races = { 3 }, areas = { 12, 1, 1519, 1537, 1657, 141 }, quests = { 5635, 5637, 5638, 5639, 5640, 5634, 5636 } },
    },
    [13896] = {
        { races = { 1 }, areas = { 1519, 1537, 1657 }, quests = { 5676, 5677, 5678 } },
    },
    [10797] = {
        { races = { 4 }, areas = { 1657, 12, 141, 1, 1519, 1537 }, quests = { 5627, 5628, 5629, 5630, 5631, 5632, 5633 } },
    },
    [2651] = {
        { races = { 4 }, areas = { 1657, 1519, 1537 }, quests = { 5672, 5673, 5674, 5675 } },
    },
    [2652] = {
        { races = { 5 }, areas = { 1497, 14, 215, 1637, 1638 }, quests = { 5658, 5660, 5661, 5662, 5663 } },
    },
    [9035] = {
        { races = { 8 }, areas = { 1637, 14, 215, 1497 }, quests = { 5652, 5654, 5655, 5656, 5657 } },
    },
    [18137] = {
        { races = { 8 }, areas = { 1638, 1497, 1637 }, quests = { 5642, 5643, 5680 } },
    },
    [1277370] = {
        { races = { 1 }, areas = { 1519, 12 }, quests = { 94773, 94774, 94775, 94776, 94777, 94778, 94779 } },
    },
    [1277331] = {
        { races = { 3 }, areas = { 1537, 1519, 1657 }, quests = { 5641, 5645, 5647 } },
    },
    [1277324] = {
        { races = { 5 }, areas = { 1638, 1637, 1497 }, quests = { 5644, 5646, 5679 } },
    },
    [1277455] = {
        { races = { 7 }, areas = { 1537, 1 }, quests = { 94817, 94821, 94822, 94823, 94824, 94825, 94826 } },
    },
    [1277462] = {
        { races = { 7 }, areas = { 1537 }, quests = { 94818, 94819, 94820 } },
    },
    [8071] = {
        { races = { 2, 6 }, areas = { 14, 215 }, quests = { 1518, 1521 } },
        { races = { 8 }, areas = { 14 }, quests = { 1518 } },
        { races = { 3 }, areas = { 1 }, quests = { 94375 } },
        { races = { 96 }, areas = { 16593 }, quests = { 92468 } },
    },
    [3599] = {
        { races = { 2, 6, 8 }, areas = { 17 }, quests = { 1527 } },
        { races = { 3 }, areas = { 1 }, quests = { 94468 } },
        { races = { 96 }, areas = { 16593 }, quests = { 97257 } },
    },
    [5394] = {
        { races = { 2, 6, 8 }, areas = { 17 }, quests = { 96 } },
        { races = { 3 }, areas = { 38 }, quests = { 94505 } },
    },
    [28272] = {
        { races = { 1, 2, 3, 4, 5, 6, 7, 8, 95, 96 }, areas = { 16 }, quests = { 9364 } },
    },
    [10140] = {
        { races = { 1, 2, 3, 4, 5, 6, 7, 8, 95, 96 }, areas = { 2557 }, quests = { 7463 } },
    },
    [697] = {
        { races = { 5 }, areas = { 1497 }, quests = { 1471 } },
        { races = { 2, 8 }, areas = { 1637 }, quests = { 1504 } },
        { races = { 1, 7 }, areas = { 1519 }, quests = { 1689 } },
    },
    [712] = {
        { races = { 5 }, areas = { 1497 }, quests = { 1474 } },
        { races = { 2, 8 }, areas = { 1637 }, quests = { 1513 } },
        { races = { 1, 7 }, areas = { 1519 }, quests = { 1739 } },
    },
    [713] = {
        { races = { 5 }, areas = { 1497 }, quests = { 65597 } },
        { races = { 2, 8 }, areas = { 1637 }, quests = { 65604 } },
        { races = { 1, 7 }, areas = { 17 }, quests = { 65603 } },
    },
    [691] = {
        { races = { 1, 2, 5, 7, 8 }, areas = { 17 }, quests = { 1795 } },
    },
    [1122] = {
        { races = { 1, 2, 5, 7, 8 }, areas = { 361 }, quests = { 7603 } },
    },
    [18540] = {
        { races = { 1, 2, 5, 7, 8 }, areas = { 4 }, quests = { 7583 } },
    },
    [5487] = {
        { races = { 4 }, areas = { 1657 }, quests = { 6001 } },
        { races = { 6 }, areas = { 1638 }, quests = { 6002 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94638 } },
    },
    [6795] = {
        { races = { 4 }, areas = { 1657 }, quests = { 6001 } },
        { races = { 6 }, areas = { 1638 }, quests = { 6002 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94638 } },
    },
    [6807] = {
        { races = { 4 }, areas = { 1657 }, quests = { 6001 } },
        { races = { 6 }, areas = { 1638 }, quests = { 6002 } },
        { races = { 95, 96 }, areas = { 16593 }, quests = { 94638 } },
    },
    [18960] = {
        { races = { 4 }, areas = { 1657 }, quests = { 5921 } },
        { races = { 6 }, areas = { 1638 }, quests = { 5922 } },
        { races = { 96 }, areas = { 1638 }, quests = { 94913 } },
        { races = { 95 }, areas = { 1519 }, quests = { 94914 } },
    },
    [768] = {
        { races = { 4, 95 }, areas = { 1657 }, quests = { 98397 } },
        { races = { 6, 96 }, areas = { 1638 }, quests = { 98362 } },
    },
    [1082] = {
        { races = { 4, 95 }, areas = { 1657 }, quests = { 98397 } },
        { races = { 6, 96 }, areas = { 1638 }, quests = { 98362 } },
    },
    [5215] = {
        { races = { 4, 95 }, areas = { 1657 }, quests = { 98397 } },
        { races = { 6, 96 }, areas = { 1638 }, quests = { 98362 } },
    },
    [1079] = {
        { races = { 4, 95 }, areas = { 1657 }, quests = { 98397 } },
        { races = { 6, 96 }, areas = { 1638 }, quests = { 98362 } },
    },
    [8946] = {
        { races = { 4, 95 }, areas = { 1657 }, quests = { 6125 } },
        { races = { 6, 96 }, areas = { 1638 }, quests = { 6130 } },
    },
    [1066] = {
        { races = { 4, 95 }, areas = { 1657 }, quests = { 5061 } },
        { races = { 6, 96 }, areas = { 1638 }, quests = { 31 } },
    },
}
