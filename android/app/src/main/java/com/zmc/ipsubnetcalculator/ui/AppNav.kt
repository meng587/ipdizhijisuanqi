package com.zmc.ipsubnetcalculator.ui

import androidx.compose.runtime.Composable
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.zmc.ipsubnetcalculator.ui.home.HomeScreen
import com.zmc.ipsubnetcalculator.ui.screens.AboutScreen
import com.zmc.ipsubnetcalculator.ui.screens.CertScreen
import com.zmc.ipsubnetcalculator.ui.screens.ConvScreen
import com.zmc.ipsubnetcalculator.ui.screens.DnsScreen
import com.zmc.ipsubnetcalculator.ui.screens.HttpScreen
import com.zmc.ipsubnetcalculator.ui.screens.IpLookupScreen
import com.zmc.ipsubnetcalculator.ui.screens.LanScreen
import com.zmc.ipsubnetcalculator.ui.screens.MacLookupScreen
import com.zmc.ipsubnetcalculator.ui.screens.PingScreen
import com.zmc.ipsubnetcalculator.ui.screens.ScanScreen
import com.zmc.ipsubnetcalculator.ui.screens.SplitScreen
import com.zmc.ipsubnetcalculator.ui.screens.TelnetScreen
import com.zmc.ipsubnetcalculator.ui.screens.UdpScreen
import com.zmc.ipsubnetcalculator.ui.screens.UnitConvScreen
import com.zmc.ipsubnetcalculator.ui.screens.WhoisScreen
import com.zmc.ipsubnetcalculator.ui.screens.WolScreen

@Composable
fun AppNav() {
    val nav = rememberNavController()
    NavHost(navController = nav, startDestination = "home") {
        composable("home") {
            HomeScreen(
                onOpenFunc = { func -> nav.navigate(func.route) },
                onOpenAbout = { nav.navigate("about") }
            )
        }
        composable("conv") { ConvScreen(onBack = { nav.popBackStack() }) }
        composable("split") { SplitScreen(onBack = { nav.popBackStack() }) }
        composable("dns") { DnsScreen(onBack = { nav.popBackStack() }) }
        composable("scan") { ScanScreen(onBack = { nav.popBackStack() }) }
        composable("telnet") { TelnetScreen(onBack = { nav.popBackStack() }) }
        composable("ping") { PingScreen(onBack = { nav.popBackStack() }) }
        composable("wol") { WolScreen(onBack = { nav.popBackStack() }) }
        composable("iplookup") { IpLookupScreen(onBack = { nav.popBackStack() }) }
        composable("lan") { LanScreen(onBack = { nav.popBackStack() }) }
        composable("mac") { MacLookupScreen(onBack = { nav.popBackStack() }) }
        composable("whois") { WhoisScreen(onBack = { nav.popBackStack() }) }
        composable("udp") { UdpScreen(onBack = { nav.popBackStack() }) }
        composable("http") { HttpScreen(onBack = { nav.popBackStack() }) }
        composable("unitconv") { UnitConvScreen(onBack = { nav.popBackStack() }) }
        composable("cert") { CertScreen(onBack = { nav.popBackStack() }) }
        composable("about") { AboutScreen(onBack = { nav.popBackStack() }) }
    }
}
