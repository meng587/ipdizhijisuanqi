package com.zmc.ipsubnetcalculator.ui

import android.net.Uri
import androidx.compose.runtime.Composable
import androidx.navigation.NavType
import androidx.navigation.navArgument
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.zmc.ipsubnetcalculator.ui.home.HomeScreen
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
import com.zmc.ipsubnetcalculator.ui.screens.WifiScreen
import com.zmc.ipsubnetcalculator.ui.screens.WolScreen

@Composable
fun AppNav() {
    val nav = rememberNavController()
    NavHost(navController = nav, startDestination = "home") {
        composable("home") {
            HomeScreen(onOpenFunc = { func -> nav.navigate(func.route) })
        }
        composable("conv") { ConvScreen(onBack = { nav.popBackStack() }) }
        composable("wifi") {
            WifiScreen(
                onBack = { nav.popBackStack() },
                onOpenLan = { nav.navigate("lan") }
            )
        }
        composable("split") { SplitScreen(onBack = { nav.popBackStack() }) }
        composable(
            "dns?scan={scan}&telnet={telnet}&ping={ping}",
            arguments = listOf(
                navArgument("scan") { type = NavType.StringType; defaultValue = "" },
                navArgument("telnet") { type = NavType.StringType; defaultValue = "" },
                navArgument("ping") { type = NavType.StringType; defaultValue = "" }
            )
        ) { entry ->
            val scan = entry.arguments?.getString("scan").orEmpty()
            val telnet = entry.arguments?.getString("telnet").orEmpty()
            val ping = entry.arguments?.getString("ping").orEmpty()
            DnsScreen(
                onBack = { nav.popBackStack() },
                onOpenScan = { ip -> nav.navigate("scan?host=${Uri.encode(ip)}") },
                onOpenTelnet = { ip -> nav.navigate("telnet?host=${Uri.encode(ip)}&port=23") },
                onOpenPing = { ip -> nav.navigate("ping?host=${Uri.encode(ip)}&port=80") }
            )
        }
        composable(
            "scan?host={host}",
            arguments = listOf(navArgument("host") { type = NavType.StringType; defaultValue = "" })
        ) { entry ->
            ScanScreen(
                onBack = { nav.popBackStack() },
                onOpenTelnet = { ip, port -> nav.navigate("telnet?host=${Uri.encode(ip)}&port=$port") },
                onOpenPing = { ip, port -> nav.navigate("ping?host=${Uri.encode(ip)}&port=$port") }
            )
        }
        composable(
            "telnet?host={host}&port={port}",
            arguments = listOf(
                navArgument("host") { type = NavType.StringType; defaultValue = "" },
                navArgument("port") { type = NavType.StringType; defaultValue = "23" }
            )
        ) { entry ->
            TelnetScreen(
                onBack = { nav.popBackStack() },
                initialHost = entry.arguments?.getString("host").orEmpty(),
                initialPort = entry.arguments?.getString("port").orEmpty()
            )
        }
        composable(
            "ping?host={host}&port={port}",
            arguments = listOf(
                navArgument("host") { type = NavType.StringType; defaultValue = "" },
                navArgument("port") { type = NavType.StringType; defaultValue = "80" }
            )
        ) { entry ->
            PingScreen(
                onBack = { nav.popBackStack() },
                initialHost = entry.arguments?.getString("host").orEmpty(),
                initialPort = entry.arguments?.getString("port").orEmpty()
            )
        }
        composable(
            "wol?host={host}",
            arguments = listOf(navArgument("host") { type = NavType.StringType; defaultValue = "" })
        ) { entry ->
            WolScreen(
                onBack = { nav.popBackStack() },
                initialHost = entry.arguments?.getString("host").orEmpty()
            )
        }
        composable("iplookup") { IpLookupScreen(onBack = { nav.popBackStack() }) }
        composable("lan") {
            LanScreen(
                onBack = { nav.popBackStack() },
                onOpenScan = { ip -> nav.navigate("scan?host=${Uri.encode(ip)}") },
                onOpenTelnet = { ip -> nav.navigate("telnet?host=${Uri.encode(ip)}&port=23") },
                onOpenPing = { ip -> nav.navigate("ping?host=${Uri.encode(ip)}&port=80") },
                onOpenWol = { ip -> nav.navigate("wol?host=${Uri.encode(ip)}") }
            )
        }
        composable("mac") { MacLookupScreen(onBack = { nav.popBackStack() }) }
        composable("whois") { WhoisScreen(onBack = { nav.popBackStack() }) }
        composable("udp") { UdpScreen(onBack = { nav.popBackStack() }) }
        composable("http") { HttpScreen(onBack = { nav.popBackStack() }) }
        composable("unitconv") { UnitConvScreen(onBack = { nav.popBackStack() }) }
        composable("cert") { CertScreen(onBack = { nav.popBackStack() }) }
    }
}
